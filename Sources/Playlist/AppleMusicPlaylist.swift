//
//  AppleMusicPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/20/25.
//

import SwiftUI

@available(macOS 10.15, *)
@available(iOS 13.0, *)
/// An AppleMusicPlaylist is a persistent static playlist that represents a Playlist created in Apple Music. The playlist's Apple ID is stored in the foreignID property of the base Playlist class.
/// The user cannot delete or edit an AppleMusicPlaylist, except through Apple Music. An AppleMusicPlaylist can be used as base playlist for a DynamicPlaylist or HistoryPlaylist. It's last used time
///  is also updated when the user plays it.
public class AppleMusicPlaylist: StaticPlaylist {
    
    public init (name: String, description: String, foreignID: String, playables: [Playable]? = nil) throws {
        try super.init (name: name, description: description, isReadOnly: true, canBeRenamed: false, canBeDeleted: false, playables: playables)
            self.set (foreignID: foreignID)
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getAppleMusicImage () -> Image {
#if os(iOS)
        let uimage = getAppleMusicUIImage ()
        return Image (uiImage: uimage!)
#endif
#if os(macOS)
        return Image (systemName: "music.quarternote.3")
#endif
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getAppleMusicUIImage () -> UIImage? {
        if let backgroundImage = UIImage (systemName: "music.note.list"), let overlayImage = UIImage (systemName: "a.circle") {
            let image = backgroundImage.overlayImage (image: overlayImage, overlayScale: 0.5)
            return image
        }
        else {
            return nil
        }
    }
#endif

    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getImage () -> Image? {
        return AppleMusicPlaylist.getAppleMusicImage ()
    }
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class PersistentAppleMusicPlaylist: AppleMusicPlaylist {
    private var playlistDb: PlaylistDb
    
    init (playlistDb: PlaylistDb, name: String, description: String, foreignID: String, playables: [Playable]? = nil, loading: Bool = false) throws {
        self.playlistDb = playlistDb
        try super.init (name: name, description: description, foreignID: foreignID, playables: playables)
        
        // When load is false, it means that a new playlist is being created, and which then needs to be saved to the database.
        if !loading {
            let persistentID = try playlistDb.saveStaticPlaylist (playlistName: name)
            self.set (persistentID: persistentID)
            
            let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: name)
            self.set (createTime: createTime)
        }
    }
    

    
}
    

