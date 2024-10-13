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
@available(macOS 10.15, *)
@available(iOS 15, *)
class Playable: SetElement, Hashable, Identifiable {
    var playableItem: PlayableItem
    var selectionId: Int = 0
    
    var filterMessage: String?

    private var audioPlayer: AVAudioPlayer? = nil
    private var audioPlayerHandler: AudioPlayerHandler? = nil
    
    // static private var currentAudioPlayer: AVAudioPlayer? = nil
    
    var id: Int { playableItem.id }
    var name: String { playableItem.name }
    
    // To conform with Equatable protocol
    static func == (lhs: Playable, rhs: Playable) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    func hash (into hasher: inout Hasher) {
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

    init (playableItem: PlayableItem) {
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
    
    func play () {
        if audioPlayer == nil {
            audioPlayer = getAudioPlayer()
        }
        
        /*
        if Playable.currentAudioPlayer != nil && audioPlayer != Playable.currentAudioPlayer {
            Playable.currentAudioPlayer!.stop ()
        }
         */
        
        audioPlayer!.prepareToPlay ()
        audioPlayer!.play ()
        
        audioPlayerHandler = AudioPlayerHandler (audioPlayable: self)
        finishedPlaying = false
        
        // Playable.currentAudioPlayer = audioPlayer
    }
    
    func playAt (atTime: Double) {
        if audioPlayer != nil {
            audioPlayer!.currentTime = atTime
        }
    }
    
    func isPlaying() -> Bool {
        return audioPlayer != nil && audioPlayer!.isPlaying
    }
    
    func pause () {
        if audioPlayer != nil {
            audioPlayer!.pause ()
        }
    }
    
    func stop () {
        if audioPlayer != nil {
            audioPlayer!.stop ()
        }
    }
    
    func getDuration() -> TimeInterval {
        if audioPlayer != nil {
            return audioPlayer!.duration
        }
        return 0
    }
    
    func getCurrentTime () -> TimeInterval {
        if audioPlayer != nil {
            return audioPlayer!.currentTime
        }
        return 0
    }
    
    func registerHandler (audioPlayerHandler: AudioPlayerHandler) {
        audioPlayer?.delegate = audioPlayerHandler
    }
    
    func evaluateAtomicOperand (operand: String) -> EvalResult {
        if name.localizedStandardContains (operand) {
            return EvalResult.True("Matched \(name)")
        }
        guard let metadata = playableItem.metadata else {
            return EvalResult.False
        }
        for (itemKey, itemValue) in metadata.metadataDict {
            if itemValue.localizedCaseInsensitiveContains (operand) {
                return EvalResult.True("Matched \(itemKey): \(itemValue)")
            }
        }
        return EvalResult.False
    }

    func evaluateRangeOperand (from: Int, to: Int) -> EvalResult {
        guard let yearString = playableItem.getProperty (property: PlayableProperty.Year) else {
            return EvalResult.False
        }
        guard let year = Int (yearString) else {
            return EvalResult.False
        }
        
        return year >= from && year <= to ? EvalResult.True("Matched Range for year \(year)") : EvalResult.False
    }
    
    func evaluatePropertyAtomicOperand (property: String, value: String) -> EvalResult {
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
@available(macOS 10.15, *)
@available(iOS 15, *)
private extension Playable {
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
    
@available(macOS 10.15, *)
@available(iOS 15, *)
extension Playable {
    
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
protocol PlayableObserver: AnyObject {
    func playableFinishedPlaying ()
}

extension PlayableObserver {
    // Have a default implementation. Currently, it is redundant. But when we have >1 methods in the PlayableObserver, then
    // it is helpful to have default implementations. This allows the observer to respond to only a subset of the state changed response
    // methods, not all.
    func playableFinishedPlaying () { }
}
