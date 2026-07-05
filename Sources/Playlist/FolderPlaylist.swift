//
//  FolderPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/16/26.
//

import SwiftUI
import MyUtilLib

fileprivate let DEFAULT_IMAGE_NAME = "arrow.up.right.square"

/// A FolderPlaylist is a non-persistent playlist that represents a Playlist created by loading music files in a Folder.
/// It is used to load all music files shared with the app. These music files are stored in a single folder managed by the app.
/// The user cannot delete a FolderPlaylist. Playables are added into it when a music file is shared with the app. The user has the ability to delete a Playable, in which case the physical
/// music file is also deleted.
/// We can consider the following future enhancements to Playables in a FolderPlaylist:
/// (1) Provide ways to add/edit properties. For now, properties need to be setup in the meta-data stored in the file.
/// (2) Provide an ability to point to a cloud folder (such as on iCloud, OneDrive) and sync with music files on the cloud folder.
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class FolderPlaylist: Playlist {
    
    private let url: URL
    private var playlistDb: PlaylistDb?
    
    // Set this to true, if a music file was added or removed from the underlying folder.
    private var needsRefresh: Bool

    // For a FolderPlaylist, the URL represents the folder where the music files reside.
    // The playlistDb (if not nil) is used to register the attributes of individual playables of the Playlist in the Db.
    // Currently, the Playlist by itself is not persistent.
    // Description is optional when initializing.
    public init (url: URL, playlistDb: PlaylistDb?, name: String, description: String = "") throws {
        self.url = url
        self.playlistDb = playlistDb
        self.needsRefresh = true
        try super.init (name: name, description: description, imageName: DEFAULT_IMAGE_NAME, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, isLocal: true)
    }
    
    // Setup FolderPlaylist to refresh its Playables list when new entries are added in the folder.
    // The newURLs represent the new entries.
    public func refreshOnChange (newURLs: [URL], propagateChange: Bool = false) {
        self.needsRefresh = true
        
        // Raise two notifications - (1) a generic .playlistChange, (2) a .folderPlaylistChange with the  newURLs passed thru'.
        if propagateChange {
            NotificationCenter.default.post (name: .playlistChange, object: self)
            
            let folderPlaylistChangeStruct = FolderPlaylistChangeStruct (folderPlaylist: self, newURLs: newURLs)
            NotificationCenter.default.post (name: .folderPlaylistChange, object: folderPlaylistChangeStruct)
        }
    }
    
    private func refreshIfNeeded () {
        if self.needsRefresh {
            self.playables = FolderPlaylist.loadFromURL (folderURL: url, playlistDb: playlistDb)
            self.needsRefresh = false
        }
    }
    
    public override func getPlayables () -> [Playable]? {
        self.refreshIfNeeded ()
        return self.playables
    }
    
    public override func getPlayableFor (playableKey: PlayableKey) -> Playable? {
        self.refreshIfNeeded ()
        return super.getPlayableFor (playableKey: playableKey)
    }
    
    // Delete has the effect of deleting the music file associated with the Playable from the URL.
    // Also the appropriate db item is also removed.
    // Return true if delete is successful.
    public func delete (playable: Playable) -> Bool {
        guard let playables = self.getPlayables () else { return false }
        
        // The playable should be fileURLPlayableItem
        guard let fileURLPlayableItem = playable.playableItem as? FileURLPlayableItem else { return false }
        
        // First check if playable is in self
        guard let index = playables.firstIndex (of: playable) else { return false }
        
        let fileURL = fileURLPlayableItem.fileURL // fileURL equals filename (no extension handling).
        do {
            try FileManager.default.removeItem (at: fileURL)
            
            // Update in-memory cache
            self.playables?.remove (at: index)
            
            if let playlistDb {
                do {
                    try playlistDb.deletePlayable (playableKey: playable.key)
                } catch {
                    // If delete from playlistDb fails, then do nothing
                }
            }
            
            // Mark for refresh and notify listeners
            self.needsRefresh = true
            NotificationCenter.default.post (name: .playlistChange, object: self)
            return true
        } catch {
            AppLog.info ("Failed to delete shared music file at: \(fileURL). Error: \(error)")
            return false
        }
    }
    
    private static func baseFilePathName (for fileURL: URL, in folderURL: URL) -> String? {
        let filePath = fileURL.standardizedFileURL.path
        var folderPath = folderURL.standardizedFileURL.path

        if !folderPath.hasSuffix("/") {
            folderPath += "/"
        }

        guard filePath.hasPrefix (folderPath) else { return nil }

        return String (filePath.dropFirst (folderPath.count))
    }
    
    private static func loadFromURL (folderURL: URL, playlistDb: PlaylistDb?) -> [Playable] {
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
                                    if let baseFilePathName = baseFilePathName (for: fileURL, in: folderURL) {
                                        
                                        let playableKey = PlayableKey (dbSource: .LOCAL_FOLDER, primaryID: baseFilePathName)
                                        let playableItem = FileURLPlayableItem (playableKey:playableKey, fileURL: fileURL, playlistDb: playlistDb)
                                        let playable = Playable (playableItem: playableItem)
                                        playables.append (playable)
                                    }
                                    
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

    // Import file represented by 'sourceURL' into a folder represented by 'destinationFolderURL'.
    // Return destination URL, if import is successful, else nil.
    public static func importURL (sourceURL: URL, destinationFolderURL: URL) -> URL? {
        let destinationURL = destinationFolderURL.appendingPathComponent (sourceURL.lastPathComponent)
        let fileManager = FileManager.default
        
        // TBD: Need to review what the following block does
        if sourceURL.startAccessingSecurityScopedResource () {
            do {
                sourceURL.stopAccessingSecurityScopedResource ()
            }
        }
        
        do {
            // Remove existing file if it exists
            try fileManager.removeItem (at: destinationURL)
        } catch {
            // No existing file found or error removing existing file.
            // Nothing to do ..
        }
        
        
        // Copy the file to the Documents directory
        do {
            do {
                // If source file may already be inside sandbox
                try FileManager.default.moveItem (at: sourceURL, to: destinationURL)
            } catch {
                // If move fails, then copy
                try FileManager.default.copyItem (at: sourceURL, to: destinationURL)
            }
            
            AppLog.info ("Audio file successfully acquired by \(destinationURL)")
            return destinationURL
        } catch {
            AppLog.error ("Error importing file: \(error.localizedDescription)")
            return nil
        }
    }
    
} // FolderPlaylist
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public struct FolderPlaylistChangeStruct {
    public let folderPlaylist: FolderPlaylist
    public let newURLs: [URL]
    
    public init(folderPlaylist: FolderPlaylist, newURLs: [URL]) {
        self.folderPlaylist = folderPlaylist
        self.newURLs = newURLs
    }
}

public extension Notification.Name {
    static let folderPlaylistChange = Notification.Name ("folderPlaylistChange")
}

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
