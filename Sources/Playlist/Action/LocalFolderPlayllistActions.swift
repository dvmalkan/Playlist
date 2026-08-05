//
//  LocalFolderPlayllistActions.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/3/26.
//

@available(iOS 17.0, *)
@available(macOS 12.0, *)
public final class PreviewPlayableAction: BaseAction {

    public let playable: Playable

    public override var name: String {
        "Preview"
    }

    public init (playable: Playable) {
        self.playable = playable
    }

    public override func perform (actionContext: ActionContext) throws {

        actionContext.localFolderPlaylist.playPreview (playable: playable)
    }
}
