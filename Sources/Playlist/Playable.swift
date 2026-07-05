//
//  Playable.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/10/24.
//

import Foundation
import SetExpression
import MyUtilLib

/// A Playable is essentially a wrapper around a PlayableItem that can be played.
/// There are no sub-types of Playable. It is a final class. The type of a Playable is determined by the type of its PlayableItem.
///  The 'id' is just a run-time id, different from the persistent-id that is associated with the Playable's persistent storage.
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class Playable: SetElement, Hashable, Identifiable {
    public var id: UUID
    public private(set) var playableItem: PlayableItem
    public var key: PlayableKey { playableItem.playableKey }
    
    // MatchDetails is set when processing an expression filter.
    // It stores details on how the Playable may have matched the expression filter.
    public private(set) var matchDetails: MatchDetails?

    public init (playableItem: PlayableItem) {
        self.id = UUID ()
        self.playableItem = playableItem
    }
    
    // Copy constructor. It is a shallow copy, does not copy PlayableItem
    public init (playable: Playable) {
        // Do not create a new playable id in shallow copy.
        // Retain the original id to retain the fact that the playableItem did not change.
        self.id = playable.id
        self.playableItem = playable.playableItem
        self.matchDetails = playable.matchDetails
    }
    
    // if matchPrimary is false, then match with secondary.
    public func matchesKey (playableKey: PlayableKey, matchPrimary: Bool = true) -> Bool {
        return self.playableItem.matchesKey (playableKey: playableKey, matchPrimary: matchPrimary)
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: Playable, rhs: Playable) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    public static func getSimplifiedTitle (title: String?) -> String? {
        guard let title else { return nil }
        
        // Remove single and double quotes from title. They can potentially create confusion when storing in sqlite db
        let simplifiedTitle = title.removeCharacters (from: "'\"")
        
        return simplifiedTitle
    }
    
    public func prepareToPlay () {
#if os(iOS)
        if self.playableItem.prepareToPlay () { return }
        // if prepareToPlay failed, then check if playableItem is MediaAudioPlayableItem. If so, then switch the item to
        // MediaControllerPlayableItem.
        // This is a kludge to workaround the problem that MediaControllerPlayableItem::isDRM () does not always return
        // the correct result.
        // Background is that if the item isDRM, then we create a MediaControllerPlayableItem. MediaAudioPlayableItem
        // does not work correctly. This is reflected in the return status of prepareToPlay () on the playableItem.
        if let mediaAudioPlayableItem = self.playableItem as? MediaAudioPlayableItem {
            let playableKey = playableItem.playableKey
            let mediaItem = mediaAudioPlayableItem.mediaItem
            let playlistDb = playableItem.playlistDb
            self.playableItem = MediaControllerPlayableItem (playableKey:playableKey, mediaItem: mediaItem, playlistDb: playlistDb)
            self.playableItem.prepareToPlay ()
        }
#endif
#if os(macOS)
        self.playableItem.prepareToPlay ()
#endif
    }
    
    public func play (userInitiated: Bool = true, audioSettings: AudioSettings? = nil) {
        self.playableItem.play (userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    public func playAt (atTime: Double, audioSettings: AudioSettings) {
        self.playableItem.playAt (atTime: atTime, audioSettings: audioSettings)
    }
    
    public func isPlaying () -> Bool {
        return self.playableItem.isPlaying ()
    }
    
    public func pause (userInitiated: Bool = true) {
        self.playableItem.pause (userInitiated: userInitiated)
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
    
    private func getMatchedPropertySet (playableProperty: PlayableProperty) -> Set<String> {
        var matchedPropertySet: Set<String> = []
        matchedPropertySet.insert (playableProperty.rawValue)
        return matchedPropertySet
    }
    
    public func set (matchDetails: MatchDetails?) {
        self.matchDetails = matchDetails
    }

    // SetElement::evaluateAtomicOperand
    public func evaluateAtomicOperand (operand: String) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForSetExpression ()
        for playableProperty in playableProperties {
            if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                
                let stringMatch = operand.match (with: propertyValue)
                if stringMatch != .noMatch {
                    if playableProperty == .Name {
                        // For name match, do not include name of operand in MatchDetails
                        // This allows all operands that match against "name" to be grouped together.
                        return OperandEvalResult.True (MatchDetails (details: "Name", stringMatch: stringMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                    } else {
                        return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(propertyValue)", stringMatch: stringMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                    }
                }
            }
        }
        
        return OperandEvalResult.False
    }

    // SetElement::evaluateAtomicOperandWord
    public func evaluateAtomicOperandWord (operand: String) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForSetExpression ()
        for playableProperty in playableProperties {
            if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                
                let stringMatch = operand.match (with: propertyValue)
                if stringMatch != .noMatch  && stringMatch != .partialMatch {
                    if playableProperty == .Name {
                        // For name match, do not include name of operand in MatchDetails
                        // This allows all operands that match against "name" to be grouped together.
                        return OperandEvalResult.True (MatchDetails (details: "Name", stringMatch: stringMatch, properties: getMatchedPropertySet(playableProperty: playableProperty)))
                    } else {
                        return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(propertyValue)", stringMatch: stringMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                    }
                }
            }
        }
        
        return OperandEvalResult.False
    }

    // SetElement::evaluateRangeOperand
    public func evaluateRangeOperand (from: Int, to: Int) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForRangeExpression ()
        for playableProperty in playableProperties {
            if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                guard let propertyInt = Int (propertyValue) else {
                    return OperandEvalResult.False
                }
                if propertyInt >= from && propertyInt <= to {
                    return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(propertyValue)", stringMatch: .exactMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                }
            }
        }
        /* old
        if let yearString = playableItem.getProperty (property: PlayableProperty.Year) {
            guard let year = Int (yearString) else {
                return OperandEvalResult.False
            }
            if year >= from && year <= to {
                return OperandEvalResult.True (MatchDetails (details: "\(PlayableProperty.Year): \(year)", stringMatch: .exactMatch, properties: getMatchedPropertySet(playableProperty: PlayableProperty.Year)))
            }
        }
        if let playCountString = playableItem.getProperty (property: PlayableProperty.PlayCount) {
            guard let playCount = Int (playCountString) else {
                return OperandEvalResult.False
            }
            if playCount >= from && playCount <= to {
                return OperandEvalResult.True (MatchDetails (details: "\(PlayableProperty.PlayCount): \(playCount)", stringMatch: .exactMatch, properties: getMatchedPropertySet (playableProperty: PlayableProperty.PlayCount)))
            }
        }
         */
        return OperandEvalResult.False
    }

    // SetElement::evaluatePropertyRangeOperand
    public func evaluatePropertyRangeOperand (property:String, from: Int, to: Int) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForRangeExpression ()
        for playableProperty in playableProperties {
            let comparisonResult = playableProperty.rawValue.localizedCaseInsensitiveCompare (property)
            if comparisonResult != ComparisonResult.orderedSame { continue }
            
            if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                guard let propertyInt = Int (propertyValue) else {
                    return OperandEvalResult.False
                }
                if propertyInt >= from && propertyInt <= to {
                    return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(propertyValue)", stringMatch: .exactMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                }
            }
        }
        return OperandEvalResult.False
    }
    
    // SetElement::evaluatePropertyAtomicOperand
    public func evaluatePropertyAtomicOperand (property: String, value: String, compareExact: Bool) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForPropertySetExpression ()
        for playableProperty in playableProperties {
            let comparisonResult = playableProperty.rawValue.localizedCaseInsensitiveCompare (property)
            if comparisonResult != ComparisonResult.orderedSame { continue }
            
            guard let propertyValue = self.playableItem.getProperty (property: playableProperty) else {
                return OperandEvalResult.False
            }
            
            if compareExact {
                let comparisonResult = propertyValue.localizedCaseInsensitiveCompare (value)
                if comparisonResult == ComparisonResult.orderedSame {
                    return OperandEvalResult.True (MatchDetails (details: "\(playableProperty)= \(propertyValue)", stringMatch: .exactMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                }
            } else {
                let stringMatch = value.match (with: propertyValue)
                if stringMatch != .noMatch {
                    return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(propertyValue)", stringMatch: stringMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                }
            }
        }
        return OperandEvalResult.False
    }
}
