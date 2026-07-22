//
//  CompoundPlaylist.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/16/26.
//

import SwiftUI

fileprivate let DEFAULT_IMAGE_NAME = "music.quarternote.3"

// A playlist that represents a collection of child playlists. The playables returned a sum of the Playables of its individual playlists.
// Initially, the compoundPlaylist is used to build AllPlaylist - as a collection of User Library Playlist and Shared Local Playlist. It is
// helpful to keep these two playlists separate to be able to edit (add/remove) Shared Local Playlist and have AllPlaylist automatically
// react to the // changes.
// We do not persist this Playlist in the Db yet. Will only be required when we allow the user to create such Playlists.
@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class CompoundPlaylist: Playlist {
    public private(set) var childPlaylists: [Playlist]
    private var needsRefresh: Bool
    
    public init (name: String, description: String, isReadOnly: Bool = false, canBeRenamed: Bool = true, canBeDeleted: Bool = true) throws {
        self.childPlaylists = []
        self.needsRefresh = false
        
        try super.init (name: name, description: description, imageName: DEFAULT_IMAGE_NAME, isReadOnly: isReadOnly, canBeRenamed: canBeRenamed, canBeDeleted: canBeDeleted)
        
        NotificationCenter.default.addObserver (self, selector: #selector (self.handlePlaylistChange), name: .playlistChange, object: nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver (self, name: .playlistChange, object: nil)
    }
    
    @objc func handlePlaylistChange (notification: NSNotification) {
        if needsRefresh { return }
        
        if let playlist: Playlist = notification.object as? Playlist {
            for childPlaylist in childPlaylists {
                if playlist == childPlaylist {
                    self.needsRefresh = true
                    NotificationCenter.default.post (name: .playlistChange, object: self)
                    break
                }
            }
        }
    }
        
    // TBD: Check for circular dependency
    public func add (childPlaylist: Playlist) {
        self.childPlaylists.append (childPlaylist)
        self.needsRefresh = true
    }
    
    
    // Refresh only if required
    public func refreshPlayables () {
        if self.needsRefresh {
            self.playables = []
            for childPlaylist in childPlaylists {
                if let childPlayables = childPlaylist.getPlayables () {
                    self.playables! = self.playables! + childPlayables
                }
            }
            self.updatePlayablesTimeStamp ()
            self.needsRefresh = false
        }
    }
    
    public override func getPlayables () -> [Playable]? {
        self.refreshPlayables ()
        return self.playables
    }
    
} // CompoundPlaylist

/*
 @available(macOS 12.0, *)
 @available(iOS 15.0, *)
 class PersistentCompoundPlaylist: CompoundPlaylist {
 private var playlistDb: PlaylistDb
 
 // Initializer when loading from a database.
 init (playlistDb: PlaylistDb, name: String, description: String) throws {
 self.playlistDb = playlistDb
 
 try super.init (name: name, description: description)
 }
 
 // Initializer when creating a new dynamic playlist, which is then required to be saved to the database.
 init (playlistDb: PlaylistDb, name: String, description: String, basePlaylist: Playlist, filterExpression: String) throws {
 self.playlistDb = playlistDb
 
 try super.init (name: name, description: description, basePlaylist: basePlaylist, filterExpression: filterExpression)
 
 guard let basePlaylistId = basePlaylist.persistentID else {
 throw ErrorPlaylistCreate.InvalidBasePlaylist ("Base playlist must have a persistent ID.")
 }
 
 let persistentID = try playlistDb.saveDynamicPlaylist (dbKey: name, basePlaylistId: basePlaylistId, filterExpression: filterExpression)
 self.set (persistentID: persistentID)
 
 let createTime = try playlistDb.updatePlaylistCreateTime (playlistName: name)
 self.set (createTime: createTime)
 }
 
 override public func setName (newName: String, propagateChange: Bool = false) throws {
 let oldName = self.name
 try super.setName (newName: newName, propagateChange: propagateChange)
 
 try playlistDb.renameLocalPlaylist (key: oldName, newName: newName)
 }
 
 override public func setFilterExpression (filterExpression: String?) {
 super.setFilterExpression (filterExpression: filterExpression)
 
 let dbKey = self.getDbKey ()
 try! playlistDb.updateDynamicPlaylistFilterExpression (dbKey: dbKey, filterExpression: filterExpression)
 }
 
 // Call super's setFilterExpression rather than this one, to avoid saving the filter expression back into the database.
 func setFilterExpressionOnLoad (filterExpression: String?) {
 super.setFilterExpression (filterExpression: filterExpression)
 }
 
 // Call super's setBasePlaylist rather than this one, to avoid saving the playlist back into the database.
 func setBasePlaylistOnLoad (basePlaylist: Playlist?) {
 super.setBasePlaylist( basePlaylist: basePlaylist)
 }
 }
 */
