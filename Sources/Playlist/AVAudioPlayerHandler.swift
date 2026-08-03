//
//  AudioPlayerHandler.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/4/24.
//

import AVFoundation

/// The AudioPlayerHandler's only job is to detect when an AVAudioPlayer finishes playing. We need to know this, to start playing the next music item.
public final class AVAudioPlayerHandler: NSObject, AVAudioPlayerDelegate {

    public func audioPlayerDidFinishPlaying (_ player: AVAudioPlayer, successfully flag: Bool) {
        FinishedPlayingNotifier.shared.raiseNotification ()
    }
}

// FinishedPlayingNotifier raises a finishedPreviewPlaying or a finishedPlaying notification depending on whether inPreview is set or not.
public final class FinishedPlayingNotifier {

    nonisolated(unsafe) public static let shared = FinishedPlayingNotifier ()

    private init () { }
    
    /// True while a preview is temporarily interrupting normal playback.
    public var inPreview: Bool = false
    
    public func raiseNotification () {
        if inPreview {
            NotificationCenter.default.post (name: .finishedPreviewPlaying, object: nil)
        } else {
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
        }
    }
}

public extension Notification.Name {
    static let finishedPlaying = Notification.Name ("finishedPlaying")
    static let finishedPreviewPlaying = Notification.Name ("finishedPreviewPlaying")
}
