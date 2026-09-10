//
//  PlaylistActions.swift
//
//  Created by Deepak Malkan on 8/6/26.
//
import Foundation

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class CreateHandpickedPlaylistAction: BaseAction {

    private let playlistName: String

    public override var name: String {
        "Create Handpicked Playlist"
    }
    
    public init (playlistName: String) {
        self.playlistName = playlistName
    }

    public override func perform (actionContext: ActionContext) throws {
        let playlistManager = actionContext.playlistManager
        let trimmedName = playlistName.trimmingCharacters (in: .whitespacesAndNewlines)
        try playlistManager.createStaticPlaylist (name: trimmedName, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class CreateSmartPlaylistAction: BaseAction {

    private let playlistName: String
    private let basePlaylist: Playlist
    private let filterExpression: String

    public override var name: String {
        "Create Smart Playlist"
    }
    
    public init (playlistName: String, basePlaylist: Playlist, filterExpression: String) {
        self.playlistName = playlistName
        self.basePlaylist = basePlaylist
        self.filterExpression = filterExpression
    }

    public override func perform (actionContext: ActionContext) throws {
        let playlistManager = actionContext.playlistManager
        let trimmedName = playlistName.trimmingCharacters (in: .whitespacesAndNewlines)
        try playlistManager.createSmartPlaylist (name: trimmedName,basePlaylist: basePlaylist, filterExpression: filterExpression, propagateChange: true) }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class DeletePlaylistAction: BaseAction {

    private let playlist: Playlist

    public override var name: String {
        "Delete Playlist"
    }
    
    public init (playlist: Playlist) {
        self.playlist = playlist
    }

    public override func perform (actionContext: ActionContext) throws {
        let playlistManager = actionContext.playlistManager
        try playlistManager.deletePlaylist (playlist: playlist, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class RenamePlaylistAction: BaseAction {

    private let playlist: Playlist
    private let newName: String

    public override var name: String {
        "Rename Playlist"
    }
    
    public init (playlist: Playlist, newName: String) {
        self.playlist = playlist
        self.newName = newName
    }

    public override func perform (actionContext: ActionContext) throws {
        let playlistManager = actionContext.playlistManager
        try playlistManager.renamePlaylist (playlist: playlist, newName: newName, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PlayPlaylistAction: BaseAction {

    private let playlistID: UUID

    public override var name: String {
        "Play Playlist"
    }
    
    public init (playlistID: UUID) {
        self.playlistID = playlistID
    }

    public override func perform (actionContext: ActionContext) throws {
        let playlistManager = actionContext.playlistManager
        if playlistManager.set (selectedId: playlistID, propagateChange: true) {
            guard let basePlaylist = playlistManager.getPlaylist (id: playlistID) else { return }
            
            let playablesManager = actionContext.playablesManager
            playablesManager.set (basePlaylist: basePlaylist, propagateChange: true)
            
            let listPlayables = playablesManager.getListPlayables (filterExpression: playablesManager.filterTextField)
            if listPlayables.count > 0 {
                playablesManager.selectedListPlayable = listPlayables[0]
                playablesManager.play (fromStart: true)
            }
        }
    }
}

