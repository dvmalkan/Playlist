//
//  FolderPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/16/26.
//

import SwiftUI

fileprivate let DEFAULT_IMAGE_NAME = "arrow.up.right.square"

/// A FolderPlaylist is a non-persistent playlist that represents a Playlist created by loading music files in a Folder. For now, it is used to load all music files shared with the app.
///  These files are stored in a single folder managed by the app.
/// The user cannot delete or a FolderPlaylist. Playables are added into it when a music file is shared with the app. The user has the ability to delete a Playable, in which case the physical
/// music file is also deleted.
/// We can consider the following future enhancements to Playables in a FolderPlaylist:
/// (1) Provide ways to add/edit properties. For now, properties need to be setup in the meta-data stored in the file.
/// (2) Provide an ability to point to a cloud folder (such as on iCloud, OneDrive) and sync with music files on the cloud folder.
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class FolderPlaylist: Playlist {
    
    private let url: URL
    private var playlistDb: PlaylistDb
    
    // Set this to true, if a music file was added or removed from the underlying folder.
    private var needsRefresh: Bool

    // For a FolderPlaylist, the URL represents the folder where the music resides.
    // The playlistDb is used to register the individual playables of the Playlist in the Db. Currently, the Playlist by itself
    // is not persistent.
    // Description is optional when initializing.
    public init (url: URL, playlistDb: PlaylistDb, name: String, description: String = "") throws {
        self.url = url
        self.playlistDb = playlistDb
        self.needsRefresh = true
        try super.init (name: name, description: description, imageName: DEFAULT_IMAGE_NAME, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, isLocal: true)
    }
    
    public func refresh (propagateChange: Bool = false) {
        self.needsRefresh = true
        
        if propagateChange {
            NotificationCenter.default.post (name: .playlistChange, object: self)
        }
    }
    
    public override func getPlayables () -> [Playable]? {
        if self.needsRefresh {
            self.playables = FolderPlaylist.loadFromURL (folderURL: url, playlistDb: playlistDb)
            self.needsRefresh = false
        }
        return self.playables
    }
    
    public static func loadFromURL (folderURL: URL, playlistDb: PlaylistDb?) -> [Playable] {
        var playables = [Playable] ()
        
        do {
            let fileManager = FileManager.default
            if let enumerator = fileManager.enumerator (at: folderURL,
                includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) {
                for case let fileURL as URL in enumerator {
                    let fileString = fileURL.absoluteString
                    do {
                        let fileAttributes = try fileURL.resourceValues (forKeys:[.isRegularFileKey])
                        if fileAttributes.isRegularFile! {
                            for suffix in SUPPORTED_AUDIO_EXTENSIONS {
                                if (fileString.hasSuffix (suffix)) {
                                    let name = fileURL.deletingPathExtension ().lastPathComponent // This preserves Unicode
                                                                               
                                    let playableItem = FileURLPlayableItem (name:name, fileURL: fileURL, playlistDb: playlistDb)
                                    // let playableItem = MediaControllerPlayableItem (name:name, playlistDb: playlistDb)
                                    let playable = Playable (playableItem: playableItem)
                                    playables.append (playable)
                                    
                                    // item with one suffix in suffixList found. Break out of the suffix loop. Go to next item
                                    break
                                }
                            }
                        }
                    } catch {
                        print (error, fileURL)
                    }
                }
            }
        }
        
        return playables
    }
} // FolderPlaylist

/*
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class PersistentFolderMusicPlaylist: FolderPlaylist {
    private var playlistDb: PlaylistDb
    
    // Initializer when loading from a database.
    init (playlistDb: PlaylistDb, key: String, description: String = "") throws {
        self.playlistDb = playlistDb
        try super.init (key: key, description: description)
    }

    // Initializer when creating a new FolderMusic playlist, which is then required to be saved to the database.
    init (playlistDb: PlaylistDb, key: String, name: String, description: String = "") throws {
        self.playlistDb = playlistDb
        try super.init (key: key, name: name, description: description)
        
        let dbKey = self.getDbKey ()
        let persistentID = try playlistDb.saveFolderMusicPlaylist (dbKey: dbKey)
        self.set (persistentID: persistentID)
            
        let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: dbKey)
        self.set (createTime: createTime)
    }
    
    public override func getDbKey () -> String {
        return getFolderMusicPlaylistKeyWithPrefix (keyWithoutPrefix: self.key)
    }
    

}

*/
