//
//  ListPlayable.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/25/24.
//
import Foundation

// A ListPlayable is a playable that is displayed in a List view. It is a wrapper around Playable.
// The main reason for a ListPlayable is to allow the same Playable be displayed in a List View multiple times.
//
// Note:
// 1. The id is not a fixed value. It changes depending on the position & number of the ListPlayable in its public ListPlayables array.
//    The id essentially indicates the position of the ListPlayable in its public ListPlayables array.
// 2. The 'groupByPropertyValue' should not be required, since it is also stored by listPlayableGroup. But there is a
//    sequencing issue here, since the 'groupByPropertyValue' is used to setup the listPlayableGroups. A better way to
//    calculate the listPlayableGroups first & then setup the listPlayables from the groups. This will be done later.
@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class ListPlayable: Identifiable, Hashable, Equatable {
    public var id: Int
    public let playable: Playable
    public private(set) var groupByPropertyValue: String?
    public private(set) var groupByPropertySecondaryValue: String?
    public private(set) var groupByPlayCount: Int = 0 // The total play count of the ListPlayables with same groupByPropertyValue.
    public private(set) var sortPriority: Double?
    public var listPlayableGroup: ListPlayableGroup?
    public var isVisible: Bool = false

    public init (id: Int, playable: Playable) {
        self.id = id
        self.playable = playable
        self.groupByPropertyValue = nil
        self.listPlayableGroup = nil
    }
    
    public func setGroupByPropertyValue (value: String?, secondaryValue: String? = nil) {
        self.groupByPropertyValue = value
        self.groupByPropertySecondaryValue = secondaryValue
    }
    
    public func set (sortPriority: Double?) {
        self.sortPriority = sortPriority
    }
        
    // The string match value is the raw value of the stringMatch property of the Playable's matchDetails multiplied by 10.
    private func getStringMatchValue (groupByProperty: PlayableProperty) -> Double? {
    // String Match Value is calculated only if groupByProperty is .Name
    if groupByProperty != .Name { return nil }
    
    var value: Double? = nil
    let matchDetails = self.playable.matchDetails
        if matchDetails != nil && matchDetails?.type != .Error {
            let rawValue = self.playable.matchDetails?.stringMatch.rawValue
            if let rawValue {
                value = Double (rawValue) * 10.0
            }
        }
        
        return value
    }
    
    // Sort priority is based on:
    // (1) How well the Playable matched its filter string. The better the match, the higher the sort priority. Call this sm = string match.
    // (2) The Playable's Like/Dislike status. Like raises sort priority, Dislike lowers it.
    //      If Like is true, then sm value is raised by 50%.
    //      If Dislike is true, then the result 100 is subtracted from the sort priority.
    // (3) The Playable's playcount. The higher the count, the lower its sort priority. Call this pc = play count.
    // The resulting sort priority = (10 / 10^pc) + sm
    public func calculateSortPriority (groupByProperty: PlayableProperty) -> Double? {
        let stringMatchValue = getStringMatchValue (groupByProperty: groupByProperty)       // "sm"
        let playCountProperty = self.playable.playableItem.getProperty (property: .PlayCount)

        var playCountSortValue: Double? = nil       // "pc"
        if let playCountProperty {
            let playCount = Double (playCountProperty)
            if let playCount {
                playCountSortValue = 10.0 / pow (10.0, playCount)
            }
        }
        
        var dislikeValue = 0.0
        if let dislikeProperty = self.playable.playableItem.getProperty (property: .Dislike) {
            if dislikeProperty == "true" {
                dislikeValue = -100.0
            }
        }
        
        if var stringMatchValue {
            if let likeProperty = self.playable.playableItem.getProperty (property: .Like) {
                if likeProperty == "true" {
                    stringMatchValue = stringMatchValue * 1.5
                }
            }
            
            if let playCountSortValue {
                return stringMatchValue + playCountSortValue + dislikeValue
            }
            else {
                return stringMatchValue + dislikeValue
            }
        } else if let playCountSortValue {
            return playCountSortValue + dislikeValue
        } else {
            return dislikeValue
        }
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
            // First compare against groupByPlayCount.
            let playCount0 = listPlayable0.groupByPlayCount
            let playCount1 = listPlayable1.groupByPlayCount
            // Higher the play count, lower the sort priority.
            if playCount0 < playCount1 {
                return ComparisonResult.orderedAscending
            } else if playCount1 < playCount0 {
                return ComparisonResult.orderedDescending
            }
            
            // If groupByPlayCount is same, compare the groupByPropertyValue.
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
            let sortPriority0 = listPlayable0.sortPriority
            let sortPriority1 = listPlayable1.sortPriority
            
            if sortPriority0 == nil {
                if sortPriority1 == nil { // both values are nil
                    // Nothing to do here.
                } else { // sortPriority1 is not nil, sortPriority0 is nil
                    return ComparisonResult.orderedDescending
                }
            } else if sortPriority1 == nil { // sortPriority1 is nil, sortPriority0 is not nil
                return ComparisonResult.orderedAscending
            } else { // both sortPriorities are not nil
                if sortPriority0! < sortPriority1! {
                    return ComparisonResult.orderedDescending
                } else if sortPriority1! < sortPriority0! {
                    return ComparisonResult.orderedAscending
                }
            }
        }
        
        if comparisonResult == ComparisonResult.orderedSame {
            // Finally compare the playable names.
            comparisonResult = listPlayable0.playable.name.localizedCaseInsensitiveCompare (listPlayable1.playable.name)
        }
        
        return comparisonResult
    }
    
    private static func shuffle (listPlayables: [ListPlayable]?, groupByDict: inout [String: [ListPlayable]], uniqueGroupByValues: inout [String]) -> [ListPlayable]? {
        guard let listPlayables = listPlayables else { return nil }
        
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
    
    static func sort (listPlayables: [ListPlayable]?, sortOrder: PlayableSortOrder) -> [ListPlayable]? {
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
        
        // We need to calculate the groupByPlayCount for each group, if the sortOrder is not Shuffle.
        if sortOrder != .Shuffle {
            for (_, listPlayables) in groupByDict {
                // Calculate the groupByPlayCount for each group.
                var groupByPlayCount = 0
                for listPlayable in listPlayables {
                    if let playCountProperty = listPlayable.playable.playableItem.getProperty (property: .PlayCount) {
                        let playCount = Int (playCountProperty) ?? 0
                        groupByPlayCount += playCount
                    }
                }
                groupByPlayCount = groupByPlayCount / listPlayables.count   // Average play count for the group.
                for listPlayable in listPlayables {
                    listPlayable.groupByPlayCount = groupByPlayCount
                }
            }
        }
        
        switch sortOrder {
        case .Ascending:
            return listPlayables.sorted { ListPlayable.compare (listPlayable0: $0, listPlayable1: $1) == ComparisonResult.orderedAscending }
        case .Descending:
            return listPlayables.sorted { ListPlayable.compare (listPlayable0: $0, listPlayable1: $1) == ComparisonResult.orderedDescending }
        case .Shuffle:
            // Note that groupByDict and uniqueGroupByValues are modified in place.
            return ListPlayable.shuffle (listPlayables: listPlayables, groupByDict: &groupByDict, uniqueGroupByValues: &uniqueGroupByValues)
        }
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: ListPlayable, rhs: ListPlayable) -> Bool {
        return lhs.playable.id == rhs.playable.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine (playable.id)
    }
}
