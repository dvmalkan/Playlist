//
//  ActionContext.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

@available(iOS 17.0, *)
@available(macOS 12.0, *)
public struct ActionContext {
    public let actionManager: ActionManager
    public let playlistManager: PlaylistManager
    public let playablesManager: PlayablesManager
    public let playlistSettings: PlaylistSettings
    
    public init (actionManager: ActionManager, playlistManager: PlaylistManager, playablesManager: PlayablesManager, playlistSettings: PlaylistSettings)
    {
        self.actionManager = actionManager
        self.playlistManager = playlistManager
        self.playablesManager = playablesManager
        self.playlistSettings = playlistSettings
    }
}
