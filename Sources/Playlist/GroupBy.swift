//
//  GroupBy.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/13/24.
//

import Foundation

public enum GroupBy: String {
    case Name = "Name"
    case Album = "Album"
    case Artist = "Artist"
    case Composer = "Composer"
    case PlayCount = "PlayCount"
    case Genre = "Genre"
    case Year = "Year"
    case Source = "Source"

    public func getPlayableProperty () -> PlayableProperty {
        switch self {
        case .Name:
            return PlayableProperty.Name
        case .Album:
            return PlayableProperty.Album
        case .Artist:
            return PlayableProperty.Artist
        case .Composer:
            return PlayableProperty.Composer
        case .PlayCount:
            return PlayableProperty.PlayCount
        case .Genre:
            return PlayableProperty.Genre
        case .Year:
            return PlayableProperty.Year
        case .Source:
            return PlayableProperty.ItemType
        }
    }
    
    static func getAll () -> [GroupBy] {
        return [.Name, .Album, .Artist, .Composer, .PlayCount, .Genre, .Year, .Source]
    }
}

public class SelectedGroupBy : Identifiable, Hashable {
    public var id: String
    public var item: GroupBy
    public var isSelected: Bool
    
    init (item: GroupBy, isSelected: Bool = true) {
        self.id = item.rawValue
        self.item = item
        self.isSelected = isSelected
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: SelectedGroupBy, rhs: SelectedGroupBy) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine (id)
    }
    
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class GroupByModel : Equatable, ObservableObject {
    public private(set) var selectedGroupByList: [SelectedGroupBy]
    public private(set) var currentGroupBy: GroupBy
    
    init (selectedGroupByList: [SelectedGroupBy], currentGroupBy: GroupBy) {
        self.selectedGroupByList = selectedGroupByList
        self.currentGroupBy = currentGroupBy
    }
    
    public func setCurrentFrom (groupBy: GroupBy, propagateChange: Bool = false) {
        if self.currentGroupBy == groupBy { return }
        self.currentGroupBy = groupBy
        if propagateChange {
            self.broadcastChange ()
        }
    }
    
    public func setCurrentFrom (rawValue: String, propagateChange: Bool = false) {
        for selectedGroupBy in self.selectedGroupByList {
            if selectedGroupBy.item.rawValue != rawValue { continue }
            
            setCurrentFrom(groupBy: selectedGroupBy.item)
            return
        }
        debugPrint ("Could not set currentGroupBy from \(rawValue)")
    }
    
    // Return the list of stored GroupBy's and the current GroupBy
    public static func load () -> GroupByModel {
        let groupByList = GroupBy.getAll ()
        var selectedGroupByList = [SelectedGroupBy] ()
        for groupBy in groupByList {
            selectedGroupByList.append (SelectedGroupBy (item: groupBy))
        }
        let currentGroupBy = groupByList[0]
        let groupByModel = GroupByModel (selectedGroupByList: selectedGroupByList, currentGroupBy: currentGroupBy)
        return groupByModel
    }
    
    // Conform to Equatable
    public static func == (lhs: GroupByModel, rhs: GroupByModel) -> Bool {
        return lhs.currentGroupBy == rhs.currentGroupBy
    }
    
    public func broadcastChange () {
        self.objectWillChange.send ()
    }
}
