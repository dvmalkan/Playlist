//
//  AppleMusicPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/20/25.
//

import SwiftUI

let APPLE_MUSIC_PLAYLIST_IMAGE_NAME = "arrow.up.right.square"

@available(macOS 10.15, *)
@available(iOS 13.0, *)

/// An AppleMusicPlaylist is a persistent static playlist that represents a Playlist created in Apple Music. The playlist's Apple ID is stored in the key property of the base Playlist class.
/// The user cannot delete or edit an AppleMusicPlaylist, except through Apple Music. An AppleMusicPlaylist can be used as base playlist for a DynamicPlaylist or HistoryPlaylist. It's last used time
///  is also updated when the user plays it.
public class AppleMusicPlaylist: StaticPlaylist {
    
    // For AppleMusic Playlist, the key (same as mediaID) is the identifier assigned by Apple Music or iTunes.
    // Name and description are optional when initializing because they are not saved in the Db, but always fetched from Apple Music using the API.
    public init (key: String, name: String = "", description: String = "") throws {
        try super.init (name: name, description: description, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, isLocal: false)
        self.set (key: key)
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getAppleMusicImage () -> Image {
        return Image (systemName: APPLE_MUSIC_PLAYLIST_IMAGE_NAME)
        /*
#if os(iOS)
        let uimage = getAppleMusicUIImage ()
        return Image (uiImage: uimage!)
#endif
#if os(macOS)
        return Image (systemName: "music.quarternote.3")
#endif
         */
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getDefaultImage () -> Image? {
        return AppleMusicPlaylist.getAppleMusicImage ()
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getUIImage () -> UIImage? {
        return AppleMusicPlaylist.getAppleMusicUIImage ()
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getAppleMusicUIImage () -> UIImage? {
        /*
        if let backgroundImage = UIImage (systemName: "music.note"), let overlayImage = UIImage (systemName: APPLE_MUSIC_PLAYLIST_IMAGE_NAME) {
            let image = backgroundImage.overlayImage (image: overlayImage, overlayScale: 0.5)
            return image
        }
        else {
            return nil
        }
         */
        return UIImage (systemName: APPLE_MUSIC_PLAYLIST_IMAGE_NAME)
    }
    
#endif

}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class PersistentAppleMusicPlaylist: AppleMusicPlaylist {
    private var playlistDb: PlaylistDb
    
    // Initializer when loading from a database.
    init (playlistDb: PlaylistDb, key: String, description: String = "") throws {
        self.playlistDb = playlistDb
        try super.init (key: key, description: description)
    }

    // Initializer when creating a new AppleMusic playlist, which is then required to be saved to the database.
    init (playlistDb: PlaylistDb, key: String, name: String, description: String = "") throws {
        self.playlistDb = playlistDb
        try super.init (key: key, name: name, description: description)
        
        let dbKey = self.getDbKey ()
        let persistentID = try playlistDb.saveAppleMusicPlaylist (dbKey: dbKey)
        self.set (persistentID: persistentID)
            
        let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: dbKey)
        self.set (createTime: createTime)
    }
    
    public override func getDbKey () -> String {
        return getAppleMusicPlaylistKeyWithPrefix (keyWithoutPrefix: self.key)
    }
    

}
    

