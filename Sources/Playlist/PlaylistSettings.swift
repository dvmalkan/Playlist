//
//  PlaylistSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/14/24.
//

import Foundation

public class LastPlayed {
    public fileprivate(set) var playlist: Playlist?
    public fileprivate(set) var playable: Playable?
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class PlaylistSettings {
    private var playlistDb: PlaylistDb?
    
    public private(set) var groupByModel: GroupByModel
    public private(set) var autoStart: Bool
    public private(set) var lastPlayed: LastPlayed
    
    public init (playlistDb: PlaylistDb? = nil) {
        self.playlistDb = playlistDb
        
        self.groupByModel = GroupByModel.load ()
        
        self.autoStart = false
        self.lastPlayed = LastPlayed ()
    }
    
    public func set (autoStart: Bool) {
        self.autoStart = autoStart
    }
    
    public func set (lastPlaylist: Playlist?) {
        self.lastPlayed.playlist = lastPlaylist
    }
    
    public func set (lastPlayable: Playable?) {
        self.lastPlayed.playable = lastPlayable
    }
}
