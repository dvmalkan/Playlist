//
//  ActionContext.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public struct ActionContext {
    public let actionManager: ActionManager
    public let playlistManager: PlaylistManager
    public let playablesManager: PlayablesManager
    public let playlistSettings: PlaylistSettings
    public let regularAudioEngineManager: AVAudioEngineManager
    public let previewAudioEngineManager: AVAudioEngineManager

    public init (actionManager: ActionManager, playlistManager: PlaylistManager, playablesManager: PlayablesManager, playlistSettings: PlaylistSettings, regularAudioEngineManager: AVAudioEngineManager, previewAudioEngineManager: AVAudioEngineManager)
    {
        self.actionManager = actionManager
        self.playlistManager = playlistManager
        self.playablesManager = playablesManager
        self.playlistSettings = playlistSettings
        self.regularAudioEngineManager = regularAudioEngineManager
        self.previewAudioEngineManager = previewAudioEngineManager
    }
}
