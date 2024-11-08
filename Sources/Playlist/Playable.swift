//
//  Playable.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/10/24.
//

import Foundation
import AVKit
import MyUtilLib
import SetExpression

/// A Playable consists of a PlayableItem that can be played.
/// The observations mechanism implementation is based on: https://www.swiftbysundell.com/articles/observers-in-swift-part-1/
/// Essentially we have created our own observations (or state changed propagation) mechanism, since we want to call a function of the observer
/// when the 'Playable" finishes playing (as represented by the var finishedPlaying) rather than just send a generic update to the observer's view.
/// At some point, we can generalize the implementation into a set of macros (TBD), or maybe use the Notification mechanism
public class Playable: SetElement, Hashable, Identifiable {
    
    public var id: Int { playableItem.id }
    public var name: String { playableItem.name }
    
    public var playableItem: PlayableItem
    public var selectionId: Int = 0
    public var isVisible: Bool = false
    
    public var filterMessage: String?

    private var audioPlayer: AVAudioPlayer?
    private var audioPlayerHandler: AudioPlayerHandler?
    private var duration: TimeInterval?
    
    public init (playableItem: PlayableItem) {
        self.playableItem = playableItem
        self.observerList = [ObjectIdentifier: Observer] ()
    }
    
    // static private var currentAudioPlayer: AVAudioPlayer? = nil
    // To conform with Equatable protocol
    public static func == (lhs: Playable, rhs: Playable) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    var finishedPlaying: Bool = false {
        didSet {
            if finishedPlaying {
                stateFinishedPlayingChanged ()
            }
        }
    }
    
    // Part of the observations mechanism.
    private var observerList = [ObjectIdentifier : Observer] ()

    private func getAudioPlayer () -> AVAudioPlayer? {
        guard let url = playableItem.url else {
            print ("URL not found")
            return nil
        }
        
        do {
            let player = try AVAudioPlayer (contentsOf: url)
            return player
        } catch {
            print ("Cannot create Audio player")
            return nil
        }
    }
    
    public func play () {
        guard let audioPlayer = getAudioPlayer () else {
            debugPrint("Cannot get Audio Player")
            return
        }
        self.audioPlayer = audioPlayer
        self.audioPlayerHandler = AudioPlayerHandler (audioPlayable: self)
        
        audioPlayer.prepareToPlay ()
        audioPlayer.play ()
        finishedPlaying = false
    }
    
    public func playAt (atTime: Double) {
        if self.audioPlayer != nil {
            self.audioPlayer!.currentTime = atTime
        }
    }
    
    public func isPlaying() -> Bool {
        return self.audioPlayer != nil && self.audioPlayer!.isPlaying
    }
    
    public func pause () {
        if self.audioPlayer != nil {
            self.audioPlayer!.pause ()
        }
    }
    
    public func stop () {
        if self.audioPlayer != nil {
            self.audioPlayer!.stop ()
            
            // On stopping,discard the audioPlayer. This ensures that audioplayer objects do not proliferate.
            // If the Playable is played again, then a new audioplayer object is created.
            self.audioPlayer!.delegate = nil
            self.audioPlayer = nil
        }
    }
    
    public func getDuration () -> TimeInterval {
        if self.duration == nil {
            // For duration, we do not use self.audioPlayer. Instead we create a temp audio player, get & cache the duration.
            // After getting the duration, we release the tmpAudioPlayer object. We need to do this, since only a limited
            // number of audioPlayer objects may be simultaneously in existence.
            guard let tmpAudioPlayer = getAudioPlayer() else {
                return 0
            }
            self.duration = tmpAudioPlayer.duration
        }
        
        return self.duration!
    }
    
    public func getCurrentTime () -> TimeInterval {
        if self.audioPlayer != nil {
            return self.audioPlayer!.currentTime
        }
        return 0
    }
    
    public func registerHandler (audioPlayerHandler: AudioPlayerHandler) {
        if self.audioPlayer == nil {
            return
        }
        
        self.audioPlayer!.delegate = audioPlayerHandler
    }
    
    public func evaluateAtomicOperand (operand: String) -> EvalResult {
        if name.localizedStandardContains (operand) {
            return EvalResult.True("Matched \(name)")
        }
        let propertyNames = PlayableProperty.getAll ()
        for propertyName in propertyNames {
            let propertyValue = self.playableItem.getProperty(property: propertyName)
            if nil == propertyValue { continue }
            
            if propertyValue!.localizedCaseInsensitiveContains(operand) {
                return EvalResult.True("Matched \(propertyName): \(propertyValue)")
            }
        }
        /*
         guard let metadata = playableItem.metadata else {
             return EvalResult.False
         }
        for (itemKey, itemValue) in metadata.metadataDict {
            if itemValue.localizedCaseInsensitiveContains (operand) {
                return EvalResult.True("Matched \(itemKey): \(itemValue)")
            }
        }
        */
        return EvalResult.False
    }

    public func evaluateRangeOperand (from: Int, to: Int) -> EvalResult {
        guard let yearString = playableItem.getProperty (property: PlayableProperty.Year) else {
            return EvalResult.False
        }
        guard let year = Int (yearString) else {
            return EvalResult.False
        }
        
        return year >= from && year <= to ? EvalResult.True("Matched Range for year \(year)") : EvalResult.False
    }
    
    public func evaluatePropertyAtomicOperand (property: String, value: String) -> EvalResult {
        let allPlayableProperties = PlayableProperty.getAll ()
        for playableProperty in allPlayableProperties {
            if !playableProperty.rawValue.localizedCaseInsensitiveContains (property) {
                continue
            }
            guard let itemValue = self.playableItem.getProperty (property: playableProperty) else {
                return EvalResult.False
            }
            
            if itemValue.localizedCaseInsensitiveContains (value) {
                return EvalResult.True("Matched \(itemValue)")
            }
        }
        return EvalResult.False
    }
}


// Part of the Observations mechanism
public extension Playable {
    struct Observer {
        weak var playableObserver: PlayableObserver?
    }
    
    func stateFinishedPlayingChanged () {
        for (id, observer) in observerList {
            guard let observer = observer.playableObserver else {
                observerList.removeValue (forKey: id)
                continue
            }
            
            observer.playableFinishedPlaying ()
        }
    }
}
    
public extension Playable {
    func addObserver (observer: PlayableObserver) {
        let id = ObjectIdentifier (observer)
        observerList[id] = Observer (playableObserver: observer)
    }
    
    func removeObserver (observer: PlayableObserver) {
        let id = ObjectIdentifier (observer)
        observerList.removeValue (forKey: id)
    }
}

// The protocol defines the set of state changed response methods that a PlayableObserver implements. For now we have only one.
public protocol PlayableObserver: AnyObject {
    func playableFinishedPlaying ()
}

public extension PlayableObserver {
    // Have a default implementation. Currently, it is redundant. But when we have >1 methods in the PlayableObserver, then
    // it is helpful to have default implementations. This allows the observer to respond to only a subset of the state changed response
    // methods, not all.
    func playableFinishedPlaying () { }
}
