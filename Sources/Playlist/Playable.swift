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
public class Playable: SetElement, Hashable, Identifiable {
    
    public let id = UUID ()
    public var name: String { playableItem.name }
    
    public var playableItem: PlayableItem
    
    public var filterMessage: String?

    private var audioPlayer: AVAudioPlayer?
    private var audioPlayerHandler: AudioPlayerHandler?
    private var duration: TimeInterval?
    
    public init (playableItem: PlayableItem) {
        self.playableItem = playableItem
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: Playable, rhs: Playable) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine(id)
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
            print ("Cannot create Audio player")
            return nil
        }
    }
    
    public func play () {
        if self.audioPlayer == nil {
            guard let audioPlayer = getAudioPlayer () else {
                debugPrint("Cannot get Audio Player")
                return
            }
            self.audioPlayer = audioPlayer
            self.audioPlayerHandler = AudioPlayerHandler (audioPlayable: self)
            
            audioPlayer.prepareToPlay ()
        }
        self.audioPlayer!.play ()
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
            guard let tmpAudioPlayer = getAudioPlayer () else {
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
        if name.matchIgnoreSpace (matchString: operand) {
            return EvalResult.True("Matched \(name)")
        }
        let propertyNames = PlayableProperty.getAll ()
        for propertyName in propertyNames {
            let propertyValue = self.playableItem.getProperty (property: propertyName)
            if nil == propertyValue { continue }
            
            if propertyValue!.matchIgnoreSpace (matchString: operand) {
                return EvalResult.True ("Matched \(propertyName): \(propertyValue!)")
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
