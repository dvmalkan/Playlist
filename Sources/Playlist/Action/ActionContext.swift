//
//  ActionContext.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

@available(iOS 17.0, *)
@available(macOS 12.0, *)
public struct ActionContext {

    let playlistManager: PlaylistManager
    let playablesManager: PlayablesManager
    let playlistSettings: PlaylistSettings
    let localFolderPlaylist: FolderPlaylist
}
