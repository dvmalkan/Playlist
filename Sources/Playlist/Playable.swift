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

    private var audioPlayer: AVAudioPlayer? = nil
    private var audioPlayerHandler: AudioPlayerHandler? = nil
    
    public init (
        playableItem: PlayableItem,
        selectionId: Int = 0,
        filterMessage: String? = nil,
        audioPlayer: AVAudioPlayer? = nil,
        audioPlayerHandler: AudioPlayerHandler? = nil,
        finishedPlaying: Bool = false,
        observerList: [ObjectIdentifier : Playable.Observer] = [ObjectIdentifier : Observer] ()) {
            
        self.playableItem = playableItem
        self.selectionId = selectionId
        self.filterMessage = filterMessage
        self.audioPlayer = audioPlayer
        self.audioPlayerHandler = audioPlayerHandler
        self.finishedPlaying = finishedPlaying
        self.observerList = observerList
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

    public init (playableItem: PlayableItem) {
        self.playableItem = playableItem
    }
    
    private func getAudioPlayer () -> AVAudioPlayer? {
        guard let url = playableItem.url else {
            print ("URL not found")
            return nil
        }
        
        do {
            let player = try AVAudioPlayer (contentsOf: url)
            return player
        } catch {
            print ("Cannot create Audio plyaer")
            return nil
        }
    }
    
    public func play () {
        if audioPlayer == nil {
            audioPlayer = getAudioPlayer()
        }
        
        audioPlayer!.prepareToPlay ()
        audioPlayer!.play ()
        
        audioPlayerHandler = AudioPlayerHandler (audioPlayable: self)
        finishedPlaying = false
    }
    
    public func playAt (atTime: Double) {
        if audioPlayer != nil {
            audioPlayer!.currentTime = atTime
        }
    }
    
    public func isPlaying() -> Bool {
        return audioPlayer != nil && audioPlayer!.isPlaying
    }
    
    public func pause () {
        if audioPlayer != nil {
            audioPlayer!.pause ()
        }
    }
    
    public func stop () {
        if audioPlayer != nil {
            audioPlayer!.stop ()
        }
    }
    
    public func getDuration() -> TimeInterval {
        if audioPlayer != nil {
            return audioPlayer!.duration
        }
        return 0
    }
    
    public func getCurrentTime () -> TimeInterval {
        if audioPlayer != nil {
            return audioPlayer!.currentTime
        }
        return 0
    }
    
    public func registerHandler (audioPlayerHandler: AudioPlayerHandler) {
        audioPlayer?.delegate = audioPlayerHandler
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
