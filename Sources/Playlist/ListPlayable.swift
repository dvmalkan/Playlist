//
//  ListPlayable.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/25/24.
//
import Foundation

// A ListPlayable is a playable that is displayed in a List view. It is a wrapper around Playable.
// The main reason for a ListPlayable is to allow the same Playable be displayed in a List View multiple times.
// ListPlayable  ── many-to-one ──►  Playable
// This is the intent of ListPlayable. But currently, all the ListPlayables are stored in a dict with PlayablesManager.
// This dict is keyed by the Playable's ID. This means that a Playable can only have one ListPlayable.
// This is a limitation of the current implementation. In the future, we will change this to allow multiple ListPlayables
// for the same Playable. See note in PlayablesManager.swift for more details on the need for the dict.
//
// The split between ListPlayable and Playable is also to separate the concerns of the List view from the Playable.
// The ListPlayable is responsible for the List view, while the Playable is responsible for the Playable's data & behavior.
//
// Note:
// 1. The positionID is not a fixed value. It changes depending on the position & number of the ListPlayable in its
//    public ListPlayables array.
//    The id indicates the position of the ListPlayable in its public ListPlayables array.
// 2. The 'groupByPropertyValue' should not be required, since it is also stored by listPlayableGroup. But there is a
//    sequencing issue here, since the 'groupByPropertyValue' is used to setup the listPlayableGroups. A better way to
//    calculate the listPlayableGroups first & then setup the listPlayables from the groups. This will be done later.
@available(macOS 13.0, *)
@available(iOS 16.0, *)
public final class ListPlayable: Identifiable, Hashable, Equatable {
    public let stableID: UUID = UUID()
    
    public var positionID: Int
    public var playable: Playable
    public var playContext: PlayContext?
    
    public var listPlayableGroup: ListPlayableGroup?
    public var isVisible: Bool = false
    
    public private(set) var groupByPropertyValue: String?
    public private(set) var groupByPropertySecondaryValue: String?
    
    public private(set) var shuffledSortPriority: Double = 0.0
    public private(set) var unShuffledSortPriority: Double = 0.0
    public private(set) var groupBySortPriority: Double = 0.0   // The average of group's ListPlayables sort priority

    public init (positionID: Int, playable: Playable, playContext: PlayContext? = nil) {
        self.positionID = positionID
        self.playable = playable
        self.playContext = playContext
        
        self.groupByPropertyValue = nil
        self.listPlayableGroup = nil
    }
    
    public func setGroupByPropertyValue (value: String?, secondaryValue: String? = nil) {
        self.groupByPropertyValue = value
        self.groupByPropertySecondaryValue = secondaryValue
    }
    
    public func set (unShuffledSortPriority: Double, shuffledSortPriority: Double) {
        self.unShuffledSortPriority = unShuffledSortPriority
        self.shuffledSortPriority = shuffledSortPriority
    }
        
    // The string match value is the raw value of the stringMatch property of the Playable's matchDetails multiplied by its stringMatchWeight.
    private func getStringMatchWeight (playlistKey: String, groupByProperty: PlayableProperty, stringMatchWeight: Double) -> Double {
        var value: Double = 0.0
        
        if let matchDetails = self.playable.getMatchDetails (playlistKey: playlistKey) {
            if matchDetails.type != .Error {
                let rawValue = matchDetails.stringMatch.rawValue
                value = Double (rawValue) * stringMatchWeight
            }
        }
        
        return value
    }
    
    // The recencyWeight calculates a penalty function p(t) as follows:
    // p(t) = −pow (e,−t/τ)
    // Where:
    //  p(t) ∈ [−1,0]
    //  when t = 0 then p = −1 (strong penalty)
    //  when t → ∞ then p → 0
    //      t = ~ 7 days then penalty ≈ negligible
    //
    //  | Time since played | p(t)    |
    //  | ----------------- | ------- |
    //  | Just now          | -1.0    |
    //  | Few hours         | ~-0.8   |
    //  | 1–2 days          | ~-0.4   |
    //  | 1 week            | ~0.0    |
    //  | Long ago          | 0.0     |
    //  | ----------------- | ------- |
    //
    // The input lastPlayed is an optional ISO8601 date string.
    private func recencyWeight (lastPlayed: String?) -> Double {
        guard let lastPlayed = lastPlayed,
              let lastPlayedDate = ISO8601DateFormatter ().date (from: lastPlayed) else { return 0.0 }

        let timeInSeconds = Date ().timeIntervalSince (lastPlayedDate)
        let tau = 2.5 * 24 * 3600.0

        return -exp(-timeInSeconds / tau) // range: [-1, 0]
    }
    
    // Sort priority is based on:
    // (1) How well the Playable matched its filter string. The better the match, the higher the sort priority.
    // (2) The Playable's Like/Dislike status. Like raises sort priority, Dislike lowers it, by the appropriate weightage in Settings
    // (3) The Playable's playcount. The higher the count, the lower its sort priority.
    // (4) The Playable's last play time. The more recent the playable's play time, the lower its sort priority.
    // (5) If the Playable is currently playing. In which case, it is pushed all the way to the top.
    // The function returns two values - the shuffled sort priority and the unshuffled sort priority
    public func calculateSortPriority (playlistKey: String, groupByProperty: PlayableProperty, playlistSettings: PlaylistSettings) -> (Double, Double) {
        let stringMatchWeight = getStringMatchWeight (playlistKey: playlistKey, groupByProperty: groupByProperty, stringMatchWeight: playlistSettings.sortStringMatchWeight)
        
        var playCountWeight = 0.0
        var lastPlayTimeWeight = 0.0
        if playlistSettings.prioritizePlayHistory {
            // set playCountWeight to a base value. Then depending on the playCount value, reduce is accordingly.
            // Thus higher playCount, lower its priority. Thereby surface up underplayed items.
            playCountWeight = playlistSettings.sortPlayCountWeight
            let playCountProperty = self.playable.playableItem.getProperty (property: .PlayCount)
            if let playCountProperty {
                let playCount = Double (playCountProperty)
                if let playCount {
                    playCountWeight = playlistSettings.sortPlayCountWeight / (playCount + 1)
                }
            }
            
            let lastPlayTime = self.playable.playableItem.getLastPlayTime ()
            lastPlayTimeWeight = recencyWeight (lastPlayed: lastPlayTime)
            lastPlayTimeWeight = lastPlayTimeWeight * playlistSettings.sortLastPlayFactor
        }
        
        var likeDislikeWeight = 0.0
        if playlistSettings.prioritizeLikeDislike {
            if let likeProperty = self.playable.playableItem.getProperty (property: .Like) {
                if likeProperty == "true" {
                    likeDislikeWeight = playlistSettings.sortLikeDislikeWeight
                }
            }
            if let dislikeProperty = self.playable.playableItem.getProperty (property: .Dislike) {
                if dislikeProperty == "true" {
                    likeDislikeWeight = -playlistSettings.sortLikeDislikeWeight
                }
            }
        }
        
        var isPlayingWeight = 0.0
        var random = Double.random (in: playlistSettings.sortShuffleLowerLimit...playlistSettings.sortShuffleUpperLimit)
        if let playContext, self.playable.isPlaying (playContext: playContext) {
            random = playlistSettings.sortShuffleUpperLimit
            isPlayingWeight = playlistSettings.sortIsPlayingWeight
        }
        
        let unshuffledSortPriority = stringMatchWeight + playCountWeight + lastPlayTimeWeight + likeDislikeWeight + isPlayingWeight
        
        // After calculating unshuffledSortPriority, we randomize it to generate a shuffle effect.
        let shuffledSortPriority = unshuffledSortPriority * random
        
        return (unshuffledSortPriority, shuffledSortPriority)
    }
    
    // Compare two ListPlayables based by the following priority order:
    // (1) groupByPlayCount, groupByPropertyValue,
    // (2) groupByPropertySecondaryValue
    // (3) sort priority
    // (4) playable name.
    static func compare (listPlayable0: ListPlayable, listPlayable1: ListPlayable) -> ComparisonResult {
        // Compare the groupByPropertyValue first.
        let value0 = listPlayable0.groupByPropertyValue
        let value1 = listPlayable1.groupByPropertyValue
        
        var comparisonResult = ComparisonResult.orderedSame
        if value0 == nil {
            if value1 == nil { // both values are nil
                // Nothing to do here.
            } else { // value1 is not nil, value0 is nil
                return ComparisonResult.orderedAscending
            }
        } else if value1 == nil { // value1 is nil, value0 is not nil
            return ComparisonResult.orderedDescending
        } else { // both values are not nil
            // First compare against groupBySortPriority.
            let groupBySortPriority0 = listPlayable0.groupBySortPriority
            let groupBySortPriority1  = listPlayable1.groupBySortPriority
            if groupBySortPriority0 < groupBySortPriority1  {
                return ComparisonResult.orderedDescending
            } else if groupBySortPriority1  < groupBySortPriority0 {
                return ComparisonResult.orderedAscending
            }
            
            // If groupBySortPriority is same, compare the groupByPropertyValue.
            comparisonResult = value0!.localizedCaseInsensitiveCompare (value1!)
            if comparisonResult != ComparisonResult.orderedSame { return comparisonResult }
            
            // if secondary value is set, in which case compare with the secondary value
            // Assume that the secondary value is numeric. Current use case is that of Track number
            let secondaryValue0 = listPlayable0.groupByPropertySecondaryValue
            let secondaryValue1 = listPlayable1.groupByPropertySecondaryValue
        
            if secondaryValue0 == nil {
                if secondaryValue1 == nil { // both secondaryValues are nil
                    // Nothing to do here.
                }
            else { // secondaryValue1 is not nil, secondaryValue0 is nil
                return ComparisonResult.orderedAscending
            }
        } else if secondaryValue1 == nil { // secondaryValue1 is nil, secondaryValue0 is not nil
            return ComparisonResult.orderedDescending
        } else {
            comparisonResult = secondaryValue0!.compare (secondaryValue1!, options: .numeric)
            }
        }
        
        if comparisonResult == ComparisonResult.orderedSame {
            // Compare the sortPriority next.
            let sortPriority0 = listPlayable0.shuffledSortPriority
            let sortPriority1 = listPlayable1.shuffledSortPriority
            
            if sortPriority0 < sortPriority1 {
                return ComparisonResult.orderedDescending
            } else if sortPriority1 < sortPriority0 {
                return ComparisonResult.orderedAscending
            }
        }
        
        if comparisonResult == ComparisonResult.orderedSame {
            // Finally compare the playable names.
            let title0 = listPlayable0.playable.playableItem.getTitle ()
            let title1 = listPlayable1.playable.playableItem.getTitle ()
            comparisonResult = title0.localizedCaseInsensitiveCompare (title1)
        }
        
        return comparisonResult
    }
    
    private static func shuffle (listPlayables: [ListPlayable]?, groupByDict: inout [String: [ListPlayable]], uniqueGroupByValues: inout [String]) -> [ListPlayable]? {
        if listPlayables == nil { return nil }
        
        for (property, _) in groupByDict {
            groupByDict[property]!.shuffle ()
        }
        
        uniqueGroupByValues.shuffle ()
        
        var shuffledListPlayables = [ListPlayable] ()
        for propertyValue in uniqueGroupByValues {
            let organizedListPlayables = groupByDict[propertyValue]
            for listPlayable in organizedListPlayables! {
                shuffledListPlayables.append (listPlayable)
            }
        }
        
        return shuffledListPlayables
    }
    
    static func sort (listPlayables: [ListPlayable]?, sortOrder: PlayableSortOrder, groupBy: GroupBy, settings: PlaylistSettings) -> [ListPlayable]? {
        guard let listPlayables = listPlayables else { return nil }
        
        let nilPropValue = "NIL"
        var groupByDict = [String: [ListPlayable]] ()   // Each entry is a ListPlayable List keyed by its groupByPropertyValue.
        var uniqueGroupByValues = [String] ()           // A list of the unique groupByPropertyValues.
        for listPlayable in listPlayables {
            let propertyValue = listPlayable.groupByPropertyValue ?? nilPropValue
            if groupByDict[propertyValue] == nil {
                uniqueGroupByValues.append (propertyValue)
                
                let organizedListPlayables = [ListPlayable] ()
                groupByDict[propertyValue] = organizedListPlayables
            }
            groupByDict[propertyValue]!.append (listPlayable)
        }
        
        // Calculate groupBySortPriority of each listPlayable.
        // We need to calculate the groupByPlayCount for each group, if the sortOrder is not Shuffle.
        if sortOrder != .Shuffle {
            let groupBySortMethod = groupBy.getSortMethod ()
            for (_, groupListPlayables) in groupByDict {
                var groupBySortPriority: Double = 0.0
                switch groupBySortMethod {
                case .ByValue:
                    groupBySortPriority = Double (groupListPlayables[0].groupByPropertyValue ?? "0.0") ?? 0.0
                case .ByWeight:
                    // Calculate the groupByPlayCount for each group.
                    // The groupBySortPriority is the maximum of its listPlayable's unshuffledSortPriority
                    for listPlayable in groupListPlayables {
                        if groupBySortPriority < listPlayable.unShuffledSortPriority {
                            groupBySortPriority = listPlayable.unShuffledSortPriority
                        }
                    }
                }
                // We randomize groupBySortPriority to generate a shuffle effect.
                var random = Double.random (in: settings.sortShuffleLowerLimit...settings.sortShuffleUpperLimit)
                if groupBySortPriority == settings.sortIsPlayingWeight {
                    random = settings.sortShuffleUpperLimit
                }
                groupBySortPriority = groupBySortPriority * random
                
                for groupListPlayable in groupListPlayables {
                    groupListPlayable.groupBySortPriority = groupBySortPriority
                }
            }
        }
        
        switch sortOrder {
        case .Recommended:
            return listPlayables.sorted { ListPlayable.compare (listPlayable0: $0, listPlayable1: $1) == ComparisonResult.orderedAscending }
        case .Shuffle:
            // Note that groupByDict and uniqueGroupByValues are modified in place.
            return ListPlayable.shuffle (listPlayables: listPlayables, groupByDict: &groupByDict, uniqueGroupByValues: &uniqueGroupByValues)
        }
    }
    
    // Equality and hashing are based on a stable row identity (stableID) so that SwiftUI List selection remains stable across re-evaluations, even when positionID changes or multiple rows wrap the same Playable.
    // To conform with Equatable protocol
    public static func == (lhs: ListPlayable, rhs: ListPlayable) -> Bool {
        return lhs.stableID == rhs.stableID
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine (stableID)
    }
}

