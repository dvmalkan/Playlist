//
//  Playable.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/10/24.
//

import Foundation
import SetExpression

/// A Playable is essentially a wrapper around a PlayableItem that can be played.
/// There are no sub-types of Playable. It is a final class. The type of a Playable is determined by the type of its PlayableItem.
///  The 'id' is just a run-time id, different from the persistent-id that is associated with the Playable's persistent storage.
@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class Playable: SetElement, Hashable, Identifiable {
    public let id = UUID ()
    public var name: String { playableItem.name }
    public var itemType: String { playableItem.itemType }
    public var playableItem: PlayableItem
    
    // MatchDetails is set when processing an expression filter.
    // It stores details on how the Playable may have matched the expression filter.
    public var matchDetails: MatchDetails?

    public init (playableItem: PlayableItem) {
        self.playableItem = playableItem
    }
    
    // Copy constructor. It is a shallow copy, does not copy PlayableItem
    public init (playable: Playable) {
        self.playableItem = playable.playableItem
        self.matchDetails = playable.matchDetails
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
    
    // SetElement::evaluateAtomicOperand
    public func evaluateAtomicOperand (operand: String) -> OperandEvalResult {
        let propertyNames = PlayableProperty.getAllForSetExpression ()
        for propertyName in propertyNames {
            if let propertyValue = self.playableItem.getProperty (property: propertyName) {
                
                let stringMatch = operand.match (with: propertyValue)
                if stringMatch != .noMatch {
                    if propertyName == .Name {
                        // For name match, do not include name of operand in MatchDetails
                        // This allows all operands that match against "name" to be grouped together.
                        return OperandEvalResult.True (MatchDetails (details: "Name", stringMatch: stringMatch))
                    } else {
                        return OperandEvalResult.True (MatchDetails (details: "\(propertyName): \(propertyValue)", stringMatch: stringMatch))
                    }
                }
            }
        }
        
        return OperandEvalResult.False
    }

    // SetElement::evaluateAtomicOperandWord
    public func evaluateAtomicOperandWord (operand: String) -> OperandEvalResult {
        let propertyNames = PlayableProperty.getAllForSetExpression ()
        for propertyName in propertyNames {
            if let propertyValue = self.playableItem.getProperty (property: propertyName) {
                
                let stringMatch = operand.match (with: propertyValue)
                if stringMatch != .noMatch  && stringMatch != .partialMatch {
                    if propertyName == .Name {
                        // For name match, do not include name of operand in MatchDetails
                        // This allows all operands that match against "name" to be grouped together.
                        return OperandEvalResult.True (MatchDetails (details: "Name", stringMatch: stringMatch))
                    } else {
                        return OperandEvalResult.True (MatchDetails (details: "\(propertyName): \(propertyValue)", stringMatch: stringMatch))
                    }
                }
            }
        }
        
        return OperandEvalResult.False
    }

    // SetElement::evaluateRangeOperand
    public func evaluateRangeOperand (from: Int, to: Int) -> OperandEvalResult {
        if let yearString = playableItem.getProperty (property: PlayableProperty.Year) {
            guard let year = Int (yearString) else {
                return OperandEvalResult.False
            }
            if year >= from && year <= to {
                return OperandEvalResult.True (MatchDetails (details: "\(PlayableProperty.Year): \(year)", stringMatch: .exactMatch))
            }
        }
        if let playCountString = playableItem.getProperty(property: PlayableProperty.PlayCount) {
            guard let playCount = Int (playCountString) else {
                return OperandEvalResult.False
            }
            if playCount >= from && playCount <= to {
                return OperandEvalResult.True (MatchDetails (details: "\(PlayableProperty.PlayCount): \(playCount)", stringMatch: .exactMatch))
            }
        }
        return OperandEvalResult.False
    }

    // SetElement::evaluatePropertyAtomicOperand
    public func evaluatePropertyAtomicOperand (property: String, value: String, compareExact: Bool) -> OperandEvalResult {
        let propertyNames = PlayableProperty.getAllForSetExpression ()
        for propertyName in propertyNames {
            let comparisonResult = propertyName.rawValue.localizedCaseInsensitiveCompare (property)
            if comparisonResult != ComparisonResult.orderedSame { continue }
            
            guard let propertyValue = self.playableItem.getProperty (property: propertyName) else {
                return OperandEvalResult.False
            }
            
            if compareExact {
                let comparisonResult = propertyValue.localizedCaseInsensitiveCompare (value)
                if comparisonResult == ComparisonResult.orderedSame {
                    return OperandEvalResult.True (MatchDetails (details: "\(propertyName)= \(propertyValue)", stringMatch: .exactMatch))
                }
            } else {
                let stringMatch = value.match (with: propertyValue)
                if stringMatch != .noMatch {
                    return OperandEvalResult.True(MatchDetails (details: "\(propertyName): \(propertyValue)", stringMatch: stringMatch))
                }
            }
        }
        return OperandEvalResult.False
    }
}
