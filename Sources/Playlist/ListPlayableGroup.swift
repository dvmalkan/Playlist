//
//  ListPlayableGroup.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/28/24.
//

// A ListPlayableGroup is a group of ListPlayables that are displayed in a List view. All such ListPlayables share a common
// property value - the property being the one that the List is groupedby.
public class ListPlayableGroup: Identifiable, Hashable, Equatable {
    public let groupByPropertyValue: String?
    public var from: Int
    public var to: Int
    public private(set) var isExpanded: Bool = true

    init (groupByPropertyValue: String?, from: Int, to: Int) {
        self.groupByPropertyValue = groupByPropertyValue
        self.from = from
        self.to = to
    }
    
    func toggleExpansion () {
        self.isExpanded.toggle ()
    }
    
    func set (isExpanded: Bool) {
        self.isExpanded = isExpanded
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: ListPlayableGroup, rhs: ListPlayableGroup) -> Bool {
        return lhs.from == rhs.from && lhs.to == rhs.to
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine (self.from)
        hasher.combine (self.to)
    }
}
