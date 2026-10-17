//
//  PlayableKey.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/17/26.
//

import MediaPlayer

@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class PlayableKey {
    // The source of the Playable from a persistence/db standpoint.
    // Currently there are two sources which provide Playables -
    // (a) The Apple Library. These consist of two user-level sub-sources - (both represented by MPMediaItem)
    //      (i) one a DRM item controlled by Apple Music and
    //      (ii) the other which represents a user-library item.
    // (b) A Local Folder. Currently, the local folder is under the control of the App.
    // dbSource is optional. If nil, then the source can be either (a) or (b) above
    public let dbSource: PlayableDbSource?
    
    // The primary ID of a PlayableItem is:
    // (1) For an Apple Library media item - the media-item's persistentID
    // (2) For a Local Folder item - the relative file-path of the item (relative to the base-folder path-name)
    // The combination of 'dbSource' + 'primaryID' needs to be unique.
    public let primaryID: String
    
    // The secondary ID is optional.
    // The secondary of a PlayableItem is:
    // (1) For an Apple Library media item - its title (aka name).
    //     We can revert to search by the title, if the persistentID changes.
    //     Currently there isn't a good way to test if/when the persistentID changes.
    //     It is possible that the persistentID can change, but under what conditions is unknown.
    //     So for now we simply have a provision of a secondary ID as a backup id. But it is not used.
    // (2) For a Local Folder item - there is no secondary key stored.
    public let secondaryID: String?
    
    // When initializing do not allow a nil dbSource.
    public init (dbSource: PlayableDbSource, primaryID: String, secondaryID: String? = nil) {
        self.dbSource = dbSource
        self.primaryID = primaryID
        self.secondaryID = secondaryID
    }
    
#if os(iOS)
    public init (mediaItem: MPMediaItem) {
        self.dbSource = .MP_MEDIA
        
        let mediaItemID = mediaItem.persistentID
        self.primaryID = "\(mediaItemID)"
        
        self.secondaryID = mediaItem.title
    }
#endif
    
    public init (playableKey: PlayableKey) {
        self.dbSource = playableKey.dbSource
        self.primaryID = playableKey.primaryID
        self.secondaryID = playableKey.secondaryID
    }
    
    // Parses 'dbPrimaryKey' into dbSource & primaryID. The dbPrimaryKey syntax is **X**-primaryID, when X = dbSource enum.
    private static func parse (dbPrimaryKey: String) -> (dbSource: PlayableDbSource?, primaryID: String) {
        for dbSource in PlayableDbSource.allCases {
            let dbSourcePrefix = dbSource.getPrefix ()
            if dbPrimaryKey.hasPrefix (dbSourcePrefix) {
                let startIndex = dbPrimaryKey.index (dbPrimaryKey.startIndex, offsetBy: dbSourcePrefix.count)
                let primaryID = String (dbPrimaryKey[startIndex...])
                return (dbSource: dbSource, primaryID: primaryID)
            }
        }
        
        // If dbPrimaryKey does not have a dbSource enum value wrapped around **X**- (where X = dbSource enum),
        // then return a nil dbSource and dbPrimaryKey as the primaryID
        return (dbSource: nil, primaryID: dbPrimaryKey)
    }
    
    public func getDbPrimaryKey () -> String {
        let dbSourcePrefix = self.dbSource?.getPrefix ()
        return "\(dbSourcePrefix ?? "")\(self.primaryID)"
        
    }
    
    // 'dbPrimaryKey' represents the primary key string as stored in Playable's Sqlite table.
    // It a composition of dbSource & primaryID
    public init (dbPrimaryKey: String, secondaryID: String? = nil) {
        (self.dbSource, self.primaryID) = PlayableKey.parse (dbPrimaryKey: dbPrimaryKey)
        self.secondaryID = secondaryID
    }
    
} // PlayableKey
