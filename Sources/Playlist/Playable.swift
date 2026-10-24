//
//  Playable.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/10/24.
//

import Foundation
import SetExpression
import MyUtilLib
import Atomics


private func getDate (string: String) -> Date? {
    let formatter = DateFormatter ()
    formatter.calendar = Calendar (identifier: .gregorian)
    formatter.locale = Locale (identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone (secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
    return formatter.date (from: string)
}

private let playableSequence = ManagedAtomic<Int64>(0)
/// Generates the next unique sequence number.
///
/// Sequence numbers are monotonically increasing for the lifetime of the
/// sequence generator. The operation is thread-safe and may be called
/// concurrently from multiple threads or tasks.
///
/// The first sequence number generated is `1`. Sequence numbers are not
/// persisted and are reset when the sequence generator is recreated.
///
/// - Returns: The next sequence number in the sequence.
func nextPlayableSequenceID () -> Int64 {
    playableSequence.wrappingIncrementThenLoad (ordering: .relaxed)
}

/// A Playable is essentially a wrapper around a PlayableItem that can be played.
/// There are no sub-types of Playable. It is a final class. The type of a Playable is determined by the type of its PlayableItem.
/// Playable  ── one-to-one ──►  PlayableItem
/// 
/// The 'id' is just a run-time id, different from the persistent-id that is associated with the Playable's persistent storage.
/// The 'id' is essentially a sequence number. Thus if there a total of 'n' Playables, then each Playable will get a sequence number id from 1 thru' 'n'.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public final class Playable: SetElement, Hashable, Identifiable {
    public let id: Int64
    public private(set) var playableItem: PlayableItem
    public var key: PlayableKey { playableItem.playableKey }
    
    // MatchDetails is set when processing an expression filter.
    // It stores details on how the Playable may have matched the expression filter.
    // There can be one MatchDetails per Playlist that the Playable is part of.
    // The MatchDetails is set when processing an expression filter for a Playlist.
    // public private(set) var matchDetails: MatchDetails?
    private var matchDetailsDict: [String: MatchDetails] = [:]

    public init (playableItem: PlayableItem) {
        self.id = nextPlayableSequenceID ()
        self.playableItem = playableItem
    }
    
    /*
    // Copy constructor. It is a shallow copy, does not copy PlayableItem
    public init (playable: Playable) {
        // Do not create new playable ids in shallow copy.
        // Retain the original ids to retain the fact that the playableItem did not change.
        self.id = playable.id
        self.playableItem = playable.playableItem
        self.matchDetailsDict = playable.matchDetailsDict
    }
     */
    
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
    
    // Return true if prepare is successful, else false
    public func prepareToPlay (playContext: PlayContext) throws {
#if os(iOS)
        do {
            try self.playableItem.prepareToPlay (playContext: playContext)
        } catch {
            // if prepareToPlay failed, then check if playableItem is MediaAudioPlayableItem. If so, then switch the item to
            // MediaControllerPlayableItem.
            // * This is a workaround for the odd situation when the item is actually an Apple DRM song, but has an URL.
            //   If the item happens to have a URL, then we created a MediaAudioPlayableItem incorrectly.
            // * This workaround does not work in the situation when the playableItem is not a MediaAudioPlayableItem.
            if let mediaAudioPlayableItem = self.playableItem as? MediaAudioPlayableItem {
                let playableKey = playableItem.playableKey
                let mediaItem = mediaAudioPlayableItem.mediaItem
                let playlistDb = playableItem.playlistDb
                self.playableItem = MediaControllerPlayableItem (playableKey:playableKey, mediaItem: mediaItem, playlistDb: playlistDb)
                
                try self.playableItem.prepareToPlay (playContext: playContext)
            } else {
                throw error
            }
        }
#endif
#if os(macOS)
        return self.playableItem.prepareToPlay (playContext: playContext)
#endif
    }
    
    public func play (playContext: PlayContext, userInitiated: Bool = true, audioSettings: AudioSettings? = nil) {
        self.playableItem.play (playContext: playContext, userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    public func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings) {
        self.playableItem.playAt (playContext: playContext, atTime: atTime, audioSettings: audioSettings)
    }
    
    public func isPlaying (playContext: PlayContext) -> Bool {
        return self.playableItem.isPlaying (playContext: playContext)
    }
    
    public func pause (playContext: PlayContext, userInitiated: Bool = true) {
        self.playableItem.pause (playContext: playContext, userInitiated: userInitiated)
    }
    
    public func stop (playContext: PlayContext) {
        self.playableItem.stop (playContext: playContext)
    }
    
    public func getDuration () -> TimeInterval {
        return self.playableItem.getDuration ()
    }
    
    public func getCurrentTime (playContext: PlayContext) -> TimeInterval {
        return self.playableItem.getCurrentTime (playContext: playContext)
    }
    
    private func getMatchedPropertySet (playableProperty: PlayableProperty) -> Set<String> {
        var matchedPropertySet: Set<String> = []
        matchedPropertySet.insert (playableProperty.rawValue)
        return matchedPropertySet
    }
    
    public func getMatchDetails (playlistKey: String) -> MatchDetails? {
        return self.matchDetailsDict[playlistKey]
    }
    public func set (playlistKey: String, matchDetails: MatchDetails?) {
        self.matchDetailsDict[playlistKey] = matchDetails
    }

    // SetElement::evaluateAtomicOperand
    public func evaluateAtomicOperand (operand: String) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForSetExpression ()
        for playableProperty in playableProperties {
            if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                
                let stringMatch = operand.match (with: propertyValue)
                if stringMatch != .noMatch {
                    if playableProperty == .Title {
                        // For title match, do not include name of operand in MatchDetails
                        // This allows all operands that match against "title" to be grouped together.
                        return OperandEvalResult.True (MatchDetails (details: "Title", stringMatch: stringMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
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
                    if playableProperty == .Title {
                        // For title match, do not include title of operand in MatchDetails
                        // This allows all operands that match against "title" to be grouped together.
                        return OperandEvalResult.True (MatchDetails (details: "Title", stringMatch: stringMatch, properties: getMatchedPropertySet(playableProperty: playableProperty)))
                    } else {
                        return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(propertyValue)", stringMatch: stringMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                    }
                }
            }
        }
        
        return OperandEvalResult.False
    }

    // SetElement::evaluateDateRangeOperand
    public func evaluateDateRangeOperand (from: Date, to: Date) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForRangeExpression ()
        for playableProperty in playableProperties {
            if playableProperty.type == .Date {
                if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                    guard let propertyDate = getDate (string: propertyValue) else {
                        return OperandEvalResult.False
                    }
                    if propertyDate >= from && propertyDate <= to {
                        let dateValueOnly = String (propertyValue.prefix(10))   // Remove the time-portion in the value.
                        return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(dateValueOnly)", stringMatch: .exactMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                    }
                }
            }
        }
        return OperandEvalResult.False
    }

    // SetElement::evaluateNumberRangeOperand
    public func evaluateIntegerRangeOperand (from: Int, to: Int) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForRangeExpression ()
        for playableProperty in playableProperties {
            if playableProperty.type == .Integer {
                if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                    guard let propertyInt = Int (propertyValue) else {
                        return OperandEvalResult.False
                    }
                    if propertyInt >= from && propertyInt <= to {
                        return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(propertyValue)", stringMatch: .exactMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                    }
                }
            }
        }
        return OperandEvalResult.False
    }

    // SetElement::evaluatePropertyDateRangeOperand
    public func evaluatePropertyDateRangeOperand (property:String, from: Date, to: Date) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForRangeExpression ()
        for playableProperty in playableProperties {
            if playableProperty.type == .Date {
                let comparisonResult = playableProperty.rawValue.localizedCaseInsensitiveCompare (property)
                if comparisonResult != ComparisonResult.orderedSame { continue }
                
                if let propertyValue = self.playableItem.getProperty (property: playableProperty) {
                    guard let propertyDate = getDate (string: propertyValue) else {
                        return OperandEvalResult.False
                    }
                    if propertyDate >= from && propertyDate <= to {
                        let dateValueOnly = String (propertyValue.prefix(10))   // Remove the time-portion in the value.
                        return OperandEvalResult.True (MatchDetails (details: "\(playableProperty): \(dateValueOnly)", stringMatch: .exactMatch, properties: getMatchedPropertySet (playableProperty: playableProperty)))
                    }
                }
            }
        } // end for loop
        return OperandEvalResult.False
    }
    
    // SetElement::evaluatePropertyRangeOperand
    public func evaluatePropertyIntegerRangeOperand (property:String, from: Int, to: Int) -> OperandEvalResult {
        let playableProperties = PlayableProperty.getAllForRangeExpression ()
        for playableProperty in playableProperties {
            if playableProperty.type == .Integer {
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
        } // end for loop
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
} // Playable
