//
//  PlayableLibrarySource.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/17/26.
//

// PlayableDbSource represents the source from which the Playable is loaded.
// It is called Db, as this value is persisted in the SQLite Db.
public enum PlayableDbSource: String, CaseIterable {
    case MP_MEDIA = "M"
    case LOCAL_FOLDER = "L"
    
    // Get prefix to attach to primary id in Playable's Sqlite table
    public func getPrefix () -> String {
        return "**\(self.rawValue)**-"    // Same format as that used for APPLE_MUSIC_PLAYLIST_KEY_PREFIX
    }
}


// PlayableLibrarySource is similar to PlayableDbSource as it represents the source library of the Playable.
// It is a user-facing categorization and is presented in the GUI, but not expected to be stored or persisted anywhere.
public enum PlayableLibrarySource {
    case APPLE_MUSIC_LIBRARY
    case APPLE_USER_LIBRARY
    case LOCAL_FOLDER_LIBRARY(String)
    case UNKNOWN_LIBRARY

    public var description: String {
        switch self {
        case .APPLE_MUSIC_LIBRARY:
            return "Apple Music"
        case .APPLE_USER_LIBRARY:
            return "User Library"
        case .LOCAL_FOLDER_LIBRARY(let description):
            return description
        case .UNKNOWN_LIBRARY:
            return "Unknown Library"
        }
    }
}
