//
//  StaticPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 10/26/24.
//
import Foundation
import SwiftUI

fileprivate let DEFAULT_IMAGE_NAME = "hand.point.up"

@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class StaticPlaylist: Playlist {
    
    public init (name: String, description: String, isReadOnly: Bool = false, canBeRenamed: Bool = true, canBeDeleted: Bool = true, isLocal: Bool = true, playables: [Playable]? = nil) throws {
        try super.init (name: name, description: description, imageName: DEFAULT_IMAGE_NAME, isReadOnly: isReadOnly, canBeRenamed: canBeRenamed, canBeDeleted: canBeDeleted, isLocal: isLocal)
        
        self.playables = playables
    }
    
    public func addPlayable (playable: Playable) {
        if hasPlayable (playable: playable) { return }
        
        if self.playables == nil {
            self.playables = [Playable] ()
        }
        
        updatePlayablesTimeStamp ()
        self.playables!.append (playable)
    }
    
    public func removePlayable (playable: Playable) {
        guard var playables else { return }
        
        for index in 0..<playables.count {
            if playables[index].matchesKey (playableKey: playable.key) {
                playables.remove (at: index)
                updatePlayablesTimeStamp ()
                return
            }
        }
    }
    
    public static func getDefaultImage () -> Image {
        return Image (systemName: DEFAULT_IMAGE_NAME)
    }
} // StaticPlaylist

@available(macOS 13.0, *)
@available(iOS 16.0, *)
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
                    try playlistDb.addStaticPlaylistPlayable (dbKey: dbKey, playableKey: playable.key)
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
        super.addPlayable (playable: playable)
        
        let dbKey = self.getDbKey ()
        try! playlistDb.addStaticPlaylistPlayable (dbKey: dbKey, playableKey: playable.key)
    }
    
    func addPlayableOnLoad (playable: Playable) {
        super.addPlayable (playable: playable)
    }

    override public func removePlayable (playable: Playable) {
        super.removePlayable(playable: playable)
        
        let dbKey = self.getDbKey ()
        try! playlistDb.removeStaticPlaylistPlayable (dbKey: dbKey, playableKey: playable.key)
    }
}
