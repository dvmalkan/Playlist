//
//  LocalFolderPlayllistActions.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

import Foundation

@available(iOS 17.0, *)
@available(macOS 12.0, *)
public final class PreviewPlayAction: BaseAction {

    private let playable: Playable

    public override var name: String {
        "Preview Play: \(playable.playableItem.getTitle ())"
    }

    public init (playable: Playable) {
        self.playable = playable
    }

    public override func perform (actionContext: ActionContext) throws {
        playable.prepareToPlay ()
        playable.play ()
        
        NotificationCenter.default.post (name: .previewPlayablePlay, object: playable)
        FinishedPlayingNotifier.shared.inPreview = true
    }
}

@available(iOS 17.0, *)
@available(macOS 12.0, *)
public final class PreviewStopAction: BaseAction {

    private let playable: Playable

    public override var name: String {
        "Preview Stop: \(playable.playableItem.getTitle ())"
    }

    public init (playable: Playable) {
        self.playable = playable
    }

    public override func perform (actionContext: ActionContext) throws {
        playable.stop ()
        NotificationCenter.default.post (name: .previewPlayableStop, object: playable)
        FinishedPlayingNotifier.shared.inPreview = false
    }
}

@available(iOS 17.0, *)
@available(macOS 12.0, *)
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

public extension Notification.Name {
    static let previewPlayablePlay = Notification.Name ("previewPlayablePlay")
    static let previewPlayableStop = Notification.Name ("previewPlayableStop")
}

