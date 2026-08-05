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

    public let playable: Playable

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

    public let playable: Playable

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
