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
    public private(set) var sortPriority: Int?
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
    
    public func set (sortPriority: Int?) {
        self.sortPriority = sortPriority
    }
        
    static func compare (listPlayable0: ListPlayable, listPlayable1: ListPlayable) -> ComparisonResult {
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
        
        let value0 = listPlayable0.groupByPropertyValue
        let value1 = listPlayable1.groupByPropertyValue
        
        var compare = ComparisonResult.orderedSame
        if value0 == nil {
            if value1 == nil { // both values are nil
                // Nothing to do here.
            } else { // value1 is not nil, value0 is nil
                return ComparisonResult.orderedAscending
            }
        } else if value1 == nil { // value1 is nil, value0 is not nil
            return ComparisonResult.orderedDescending
        } else { // both values are not nil
            compare = value0!.localizedCaseInsensitiveCompare (value1!)
            if compare != ComparisonResult.orderedSame { return compare }
            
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
            compare = secondaryValue0!.compare (secondaryValue1!, options: .numeric)
            }
        }
        
        if compare == ComparisonResult.orderedSame {
            compare = listPlayable0.playable.name.localizedCaseInsensitiveCompare (listPlayable1.playable.name)
        }
        
        return compare
    }
    
    static func shuffle (listPlayables: [ListPlayable]?) -> [ListPlayable]? {
        guard let listPlayables = listPlayables else { return nil }
        
        let nilPropValue = "NIL"
        var organizedDict = [String: [ListPlayable]] ()
        var uniqueProperties = [String] ()
        for listPlayable in listPlayables {
            let property = listPlayable.groupByPropertyValue ?? nilPropValue
            if organizedDict[property] == nil {
                uniqueProperties.append (property)
                
                let organizedListPlayables = [ListPlayable] ()
                organizedDict[property] = organizedListPlayables
            }
            organizedDict[property]!.append (listPlayable)
        }
        
        for (property, _) in organizedDict {
            organizedDict[property]!.shuffle ()
        }
        
        uniqueProperties.shuffle ()
        
        var shuffledListPlayables = [ListPlayable] ()
        for property in uniqueProperties {
            let organizedListPlayables = organizedDict[property]
            for listPlayable in organizedListPlayables! {
                shuffledListPlayables.append (listPlayable)
            }
        }
        
        return shuffledListPlayables
    }
    
    static func sort (listPlayables: [ListPlayable]?, sortOrder: PlayableSortOrder) -> [ListPlayable]? {
        guard let listPlayables = listPlayables else { return nil }
        
        switch sortOrder {
        case .Ascending:
            return listPlayables.sorted { ListPlayable.compare (listPlayable0: $0, listPlayable1: $1) == ComparisonResult.orderedAscending }
        case .Descending:
            return listPlayables.sorted { ListPlayable.compare (listPlayable0: $0, listPlayable1: $1) == ComparisonResult.orderedDescending }
        case .Shuffle:
            return ListPlayable.shuffle (listPlayables: listPlayables)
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
