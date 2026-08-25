//
//  LocalFolderPlayllistActions.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

import Foundation

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PreviewPlayAction: BaseAction {

    private let playable: Playable

    public override var name: String {
        "Preview Play: \(playable.playableItem.getTitle ())"
    }

    public init (playable: Playable) {
        self.playable = playable
    }

    public override func perform (actionContext: ActionContext) throws {
        let playContext = PlayContext (audioEngineManager: actionContext.previewAudioEngineManager)
        if playable.prepareToPlay (playContext: playContext) {
            playable.play (playContext: playContext)
            
            NotificationCenter.default.post (name: .previewPlayablePlay, object: playable)
            FinishedPlayingNotifier.shared.inPreview = true
        }
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class PreviewStopAction: BaseAction {

    private let playable: Playable

    public override var name: String {
        "Preview Stop: \(playable.playableItem.getTitle ())"
    }

    public init (playable: Playable) {
        self.playable = playable
    }

    public override func perform (actionContext: ActionContext) throws {
        let playContext = PlayContext (audioEngineManager: actionContext.previewAudioEngineManager)
        playable.stop (playContext: playContext)
        NotificationCenter.default.post (name: .previewPlayableStop, object: playable)
        FinishedPlayingNotifier.shared.inPreview = false
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class DeletePlayableAction: BaseAction {

    private let folderPlaylist: FolderPlaylist
    private let playableKey: PlayableKey

    public override var name: String {
        "Delete playable: \(playableKey)"
    }

    public init (folderPlaylist: FolderPlaylist, playableKey: PlayableKey) {
        self.folderPlaylist = folderPlaylist
        self.playableKey = playableKey
    }

    public override func perform (actionContext: ActionContext) throws {
        try folderPlaylist.delete (playableKey: playableKey, propagateChange: true)
    }
}

@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class ImportAudioFileAction: BaseAction {

    private let folderPlaylist: FolderPlaylist
    private let sourceURL: URL

    public override var name: String {
        "Import Audio File"
    }

    public init (folderPlaylist: FolderPlaylist, sourceURL: URL) {
        self.folderPlaylist = folderPlaylist
        self.sourceURL = sourceURL
    }

    public override func performAsync (actionContext: ActionContext) async throws {
        try await folderPlaylist.importAudioFile (sourceURL: sourceURL, propagateChange: true)
    }
}

// try folderPlaylist.exportAudioFile (playableKey: playable.key, destinationFolder: destinationFolder, exportPolicy: exportPolicy)
@available(iOS 16.0, *)
@available(macOS 13.0, *)
public final class ExportAudioFileAction: BaseAction {

    private let folderPlaylist: FolderPlaylist
    private let playableKey: PlayableKey
    private let destinationFolder: URL
    private let exportPolicy: ExportPolicy

    public override var name: String {
        "Import Audio File"
    }

    public init (folderPlaylist: FolderPlaylist, playableKey: PlayableKey, destinationFolder: URL, exportPolicy: ExportPolicy) {
        self.folderPlaylist = folderPlaylist
        self.playableKey = playableKey
        self.destinationFolder = destinationFolder
        self.exportPolicy = exportPolicy
    }

    public override func perform (actionContext: ActionContext) throws {
        try folderPlaylist.exportAudioFile (playableKey: playableKey, destinationFolder: destinationFolder, exportPolicy: exportPolicy)
    }
}

public extension Notification.Name {
    static let previewPlayablePlay = Notification.Name ("previewPlayablePlay")
    static let previewPlayableStop = Notification.Name ("previewPlayableStop")
}

