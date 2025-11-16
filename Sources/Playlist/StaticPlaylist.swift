//
//  StaticPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/26/24.
//
import Foundation
import SwiftUI

public let STATIC_PLAYLIST_DEFAULT_IMAGE_NAME = "hand.point.up"

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class StaticPlaylist: Playlist {
    
    private var imageName: String = STATIC_PLAYLIST_DEFAULT_IMAGE_NAME
    
    public init (name: String, description: String, isReadOnly: Bool = false, canBeRenamed: Bool = true, canBeDeleted: Bool = true, isLocal: Bool = true, playables: [Playable]? = nil) throws {
        try super.init (name: name, description: description, isReadOnly: isReadOnly, canBeRenamed: canBeRenamed, canBeDeleted: canBeDeleted, isLocal: isLocal)
        
        self.playables = playables
    }
    
    public func getPlayableFor (playableName: String) -> Playable? {
        guard let playables else { return nil }
        
        for playable in playables {
            if playable.name == playableName {
                return playable
            }
        }
        
        return nil
    }
    
    public func hasPlayable (playable: Playable) -> Bool {
        return getPlayableFor (playableName: playable.name) != nil
    }

    public func addPlayable (playable: Playable) {
        if hasPlayable(playable: playable) { return }
        
        if self.playables == nil {
            self.playables = [Playable] ()
        }
        
        self.playables!.append (playable)
    }
    
    public func removePlayable (playable: Playable) {
        if self.playables == nil {
            return
        }
        
        for index in 0..<self.playables!.count {
            if playables![index].name == playable.name {
                playables!.remove (at: index)
                return
            }
        }
    }
    
    public func set (imageName: String) {
        self.imageName = imageName
    }
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getImage (imageName: String = STATIC_PLAYLIST_DEFAULT_IMAGE_NAME) -> Image {
        return Image (systemName: imageName)
    }
    
#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public static func getUIImage (imageName: String = STATIC_PLAYLIST_DEFAULT_IMAGE_NAME) -> UIImage? {
        return UIImage (systemName: imageName)
    }
#endif
    
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getDefaultImage () -> Image? {
        return StaticPlaylist.getImage (imageName: imageName)
    }

#if os(iOS)
    @available(iOS 13.0, *)
    @available(macOS 11.0, *)
    public override func getDefaultUIImage () -> UIImage? {
        return StaticPlaylist.getUIImage (imageName: imageName)
    }
#endif
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
class PersistentStaticPlaylist: StaticPlaylist {
    private var playlistDb: PlaylistDb
    
    init (playlistDb: PlaylistDb, name: String, description: String, playables: [Playable]? = nil, loading: Bool = false) throws {
        self.playlistDb = playlistDb
        try super.init (name: name, description: description, isReadOnly: false, canBeRenamed: true, canBeDeleted: true, playables: playables)
        
        // When load is false, it means that a new playlist is being created, and which then needs to be saved to the database.
        if !loading {
            let persistentID = try playlistDb.saveStaticPlaylist (dbKey: name)
            self.set (persistentID: persistentID)
            
            let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: name)
            self.set (createTime: createTime)
            
            if playables != nil {
                let dbKey = self.getDbKey ()
                for playable in playables! {
                    try playlistDb.addStaticPlaylistPlayable (dbKey: dbKey, playableName: playable.name)
                }
            }
        }
    }
    
    override public func setName (newName: String, propagateChange: Bool = false) throws {
        let oldName = self.name
        try super.setName (newName: newName, propagateChange: propagateChange)
        
        try playlistDb.renameLocalPlaylist (key: oldName, newName: newName)
    }
    
    override public func addPlayable (playable: Playable) {
        super.addPlayable(playable: playable)
        
        let dbKey = self.getDbKey ()
        try! playlistDb.addStaticPlaylistPlayable (dbKey: dbKey, playableName: playable.name)
    }
    
    func addPlayableOnLoad (playable: Playable) {
        super.addPlayable (playable: playable)
    }

    override public func removePlayable (playable: Playable) {
        super.removePlayable(playable: playable)
        
        let dbKey = self.getDbKey ()
        try! playlistDb.removeStaticPlaylistPlayable (dbKey: dbKey, playableName: playable.name)
    }
}
