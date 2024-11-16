//
//  PlaylistSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/14/24.
//

import Foundation

public class LastPlayed {
    public var playlist: Playlist?
    public var playable: Playable?
}

@available(iOS 13.0, *)
public class PlaylistSettings {
    public var groupByModel: GroupByModel
    public var autoStart: Bool
    public var lastPlayed: LastPlayed
    
    public init () {
        groupByModel = GroupByModel.load ()
        autoStart = false
        lastPlayed = LastPlayed ()
    }
}

