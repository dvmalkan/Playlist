//
//  ListPlayable.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/25/24.
//

// A ListPlayable is a playable that is displayed in a List view. It is a wrapper around Playable.
// The main reason for a ListPlayable is to allow the same Playable be displayed in a List View multiple times.
public class ListPlayable: Hashable, Equatable {
    public let playable: Playable
    public let selectionId: Int
    public var isVisible: Bool = false

    public init (playable: Playable, selectionId: Int) {
        self.playable = playable
        self.selectionId = selectionId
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
