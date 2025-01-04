//
//  Playable.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/10/24.
//

import Foundation
import SetExpression

/// A Playable is essentially a wrapper around a PlayableItem that can be played.
///  The 'id' is just a run-time id, different from the persistent-id that is associated with the Playable's persistent storage.
public class Playable: SetElement, Hashable, Identifiable {
    public let id = UUID ()
    public var name: String { playableItem.name }
    public var playableItem: PlayableItem
    
    // Set when processing an expression filter. The string has a message that describes what caused the Playable to pass the filter.
    public var filterMessage: String?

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
    
    public func play (playerContext: PlayerContext) {
        self.playableItem.play (playerContext: playerContext)
    }
    
    public func playAt (atTime: Double, playerContext: PlayerContext) {
        self.playableItem.playAt (atTime: atTime, playerContext: playerContext)
    }
    
    public func isPlaying (playerContext: PlayerContext) -> Bool {
        return self.playableItem.isPlaying (playerContext: playerContext)
    }
    
    public func pause (playerContext: PlayerContext) {
        self.playableItem.pause (playerContext: playerContext)
    }
    
    public func stop (playerContext: PlayerContext) {
        self.playableItem.stop (playerContext: playerContext)
    }
    
    public func getDuration (playerContext: PlayerContext) -> TimeInterval {
        return self.playableItem.getDuration ()
    }
    
    public func getCurrentTime (playerContext: PlayerContext) -> TimeInterval {
        return self.playableItem.getCurrentTime (playerContext: playerContext)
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
    
    public func evaluatePropertyAtomicOperand (property: String, value: String, compareExact: Bool) -> EvalResult {
        let allPlayableProperties = PlayableProperty.getAll ()
        for playableProperty in allPlayableProperties {
            let comparisonResult = playableProperty.rawValue.localizedCaseInsensitiveCompare (property)
            if comparisonResult != ComparisonResult.orderedSame { continue }
            
            guard let itemValue = self.playableItem.getProperty (property: playableProperty) else {
                return EvalResult.False
            }
            
            if compareExact {
                let comparisonResult = itemValue.localizedCaseInsensitiveCompare(value)
                if comparisonResult == ComparisonResult.orderedSame {
                    return EvalResult.True("Matched \(itemValue)")
                }
                
            } else {
                if itemValue.localizedCaseInsensitiveContains (value) {
                    return EvalResult.True("Matched \(itemValue)")
                }
            }
        }
        return EvalResult.False
    }
}
