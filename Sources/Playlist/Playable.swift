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
///  The 'id' is just a run-time id, different from the persistent-id that is associated with the Playable's persistent storage.
public class Playable: SetElement, Hashable, Identifiable {
    
    public let id = UUID ()
    public var name: String { playableItem.name }
    
    public var playableItem: PlayableItem
    
    public var filterMessage: String?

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
    
    public func play () {
        self.playableItem.play ()
    }
    
    public func playAt (atTime: Double) {
        self.playableItem.playAt (atTime: atTime)
    }
    
    public func isPlaying () -> Bool {
        return self.playableItem.isPlaying ()
    }
    
    public func pause () {
        self.playableItem.pause ()
    }
    
    public func stop () {
        self.playableItem.stop ()
    }
    
    public func getDuration () -> TimeInterval {
        return self.playableItem.getDuration ()
    }
    
    public func getCurrentTime () -> TimeInterval {
        return self.playableItem.getCurrentTime ()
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
