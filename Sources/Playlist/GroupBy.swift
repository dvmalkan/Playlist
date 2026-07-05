//
//  GroupBy.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/13/24.
//

import Foundation

public enum GroupBySortMethod {
    case ByWeight
    case ByValue
}

public enum GroupBy: String, CaseIterable, Identifiable {
    
    public var id: String { self.rawValue }
    
    case None = "None"
    case Automatic = "Automatic"
    case Album = "Album"
    case Artist = "Artist"
    case Composer = "Composer"
    case PlayCount = "PlayCount"
    case Genre = "Genre"
    case Year = "Year"
    case Source = "Source"

    public func getPlayableProperty () -> PlayableProperty {
        switch self {
        case .Automatic:
            return PlayableProperty.Name
        case .None:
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
            return PlayableProperty.UserSource
        }
    }
    
    public func getSortMethod () -> GroupBySortMethod {
        switch self {
        case .PlayCount:
            return GroupBySortMethod.ByValue
        case .Year:
            return GroupBySortMethod.ByValue
        default:
            return GroupBySortMethod.ByWeight
        }
    }
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class GroupByModel : Equatable, ObservableObject {
    public private(set) var groupByList: [GroupBy]
    public private(set) var currentGroupBy: GroupBy
    
    init (groupByList: [GroupBy], currentGroupBy: GroupBy) {
        self.groupByList = groupByList
        self.currentGroupBy = currentGroupBy
    }
    
    private func setCurrentFrom (groupBy: GroupBy, propagateChange: Bool = false) {
        if self.currentGroupBy == groupBy { return }
        self.currentGroupBy = groupBy
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .groupByChange, object: groupBy)
        }
    }
    
    // This function is internal by design. Use the PlaylistSettings to set current GroupBy for public access.
    func setCurrentFrom (rawValue: String, propagateChange: Bool = false) throws {
        for groupBy in self.groupByList {
            if groupBy.rawValue != rawValue { continue }
            
            setCurrentFrom (groupBy: groupBy, propagateChange: propagateChange)
            return
        }
        throw ErrorGroupByModel.CannotSetCurrentGroupBy ("Could not set currentGroupBy from \(rawValue)")
    }
    
    // Return the list of stored GroupBy's and the current GroupBy
    public static func load () -> GroupByModel {
        let groupByList = GroupBy.allCases
        let currentGroupBy = groupByList[0]
        
        let groupByModel = GroupByModel (groupByList: groupByList, currentGroupBy: currentGroupBy)
        return groupByModel
    }
    
    // Conform to Equatable
    public static func == (lhs: GroupByModel, rhs: GroupByModel) -> Bool {
        return lhs.currentGroupBy == rhs.currentGroupBy
    }
}
public extension Notification.Name {
    static let groupByChange = Notification.Name ("groupByChange")
}

