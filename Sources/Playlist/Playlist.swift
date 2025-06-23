//
//  Playlist.swift
//  my-music-app
//
//  Created by Deepak Malkan on 10/3/24.
//

import SwiftUI
import SetExpression

/// Base class. A Playlist has a name and an array of Playable instances. There are two types of Playlists.
/// The first is a traditional Playlist which is a static array of 0 or more Playables.
/// The second is a dynamic Playlist which is specified by a Filter (SetExpression) which on evaluation generates an array of 0 or more Playables.
/// Each of these two types of Playlists can be saved on disk. The base class by itself is not saved or persisted on disk.
@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class Playlist: SetElement, Hashable, Identifiable, ObservableObject {
    public private(set) var name: String
    public private(set) var description: String
    public private(set) var lastPlayTime: String? = nil // The last time a playable from this playlist was played. Stored as a ISO 8601 string.

    public let id = UUID ()
    public let isReadOnly: Bool     // Read-only playlists cannot be modified, such as for a StaticPlaylist's its Playables list cannot be changed
    public let canBeRenamed: Bool   // Playlists can be renamed. This is independent of its isReadOnly property.
    public let canBeDeleted: Bool   // Playlists can be deleted. This is independent of its isReadOnly property.
    public var selectionId: Int?

    var playables: [Playable]?
    private(set) var playablesTimeStamp: Double?      // Set when playables is changed

    init (name: String, description: String, isReadOnly: Bool = false, canBeRenamed: Bool = true, canBeDeleted: Bool = true, selectionId: Int? = nil, playables: [Playable]? = nil) throws {
        if name == "" {
            throw ErrorPlaylistCreate.NullName ("Playlist should have a name")
        }
        
        self.name = name
        self.description = description
        self.isReadOnly = isReadOnly
        self.canBeRenamed = canBeRenamed
        self.canBeDeleted = canBeDeleted
        self.selectionId = selectionId
        self.playables = playables
    }
    
    public func setName (newName: String, propagateChange: Bool = false) throws {
        self.name = newName
        
        if propagateChange {
            self.objectWillChange.send ()
        }
    }
    
    // Input time format is ISO 8601 string format, such as "2024-10-03T12:34:56Z"
    public func set (lastPlayTime: String?) {
        self.lastPlayTime = lastPlayTime
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getImage () -> Image? {
        return nil
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public func getUIImage () -> UIImage? {
        return nil
    }
#endif
    
    public func getPlayables () -> [Playable]? {
        return self.playables
    }
    
    func updatePlayablesTimeStamp () {
        self.playablesTimeStamp = NSDate ().timeIntervalSince1970
    }
    
    public func evaluateAtomicOperand (operand: String) -> OperandEvalResult {
        if self.name.localizedStandardContains (operand) {
            return OperandEvalResult.True(MatchDetails (details: "Matched \(self.name)"))
        }
        return OperandEvalResult.False
    }

    public func evaluateRangeOperand (from: Int, to: Int) -> OperandEvalResult {
        return OperandEvalResult.False
    }
    
    public func evaluatePropertyAtomicOperand (property: String, value: String, compareExact: Bool) -> OperandEvalResult {
        return OperandEvalResult.False
    }
    
    @discardableResult
    public func getDuration () -> TimeInterval {
        guard let playables = playables else {
            return 0
        }
        
        var duration: TimeInterval = 0
        for playable in playables {
            duration = duration + playable.getDuration ()
        }
        
        return duration
    }
    
    // To conform with Equatable protocol
    public static func == (lhs: Playlist, rhs: Playlist) -> Bool {
        return lhs.id == rhs.id
    }

    // To conform with Hashable protocol
    public func hash (into hasher: inout Hasher) {
        hasher.combine (id)
    }
}
