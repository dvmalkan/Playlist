//
//  PlaylistSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/14/24.
//

import Foundation

@available(iOS 13.0, *)
public class PlaylistSettings {
    public var groupByModel: GroupByModel
    
    public init () {
        groupByModel = GroupByModel.load ()
    }
}

