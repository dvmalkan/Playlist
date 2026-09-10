//
//  MPMusicPlayerManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/23/26.
//

import MediaPlayer
import MyUtilLib

#if os(iOS)

// Like MPMusicPlaybackState, but with only three states.
private enum PlaybackState {
    case PlayingState
    case PausedState
    case StoppedState
}

@available(iOS 16, *)
final class MPMusicPlayerManager {

    private let mediaItem: MPMediaItem
    private var inQueue = false
    private var queuePositioningDone = false
    private var playbackTimer: Timer?
    private let middleTrack = 1
    private var lastObservedPlayerState: MPMusicPlaybackState = .stopped
    private var playbackState: PlaybackState = .StoppedState

    private var musicPlayer: MPMusicPlayerController { MPMusicPlayerController.applicationMusicPlayer }

    init (mediaItem: MPMediaItem) {
        self.mediaItem = mediaItem
    }

    deinit {
        clearStopVariables ()
    }

    private func isNowPlayingItem () -> Bool {
        guard let now = musicPlayer.nowPlayingItem else { return false }
        return now.persistentID == mediaItem.persistentID
    }

    // Setup a queue of three "mediaitems". This allows us to detect when the user hits next or previous in
    // the nowPlaying view. The timer function below, taps the current mediaItem playing, to figure out if
    // the user has hit next or previous in nowPlaying view. The reason we have to do this is that the mpMusicPlayerController
    // takes over the nowPlaying view and does not provide any notifications on state change. The timer function below
    // regenerates the necessary notifications by continuously polling the state of mediaitem that is playing.
    private func setQueue () {
        musicPlayer.shuffleMode = .off
        musicPlayer.repeatMode = .none

        let collection = MPMediaItemCollection ( items: [mediaItem, mediaItem, mediaItem])

        musicPlayer.setQueue (with: collection)
        inQueue = true
        queuePositioningDone = false
    }

    private func clearQueue () {
        musicPlayer.stop ()
        musicPlayer.setQueue (with: MPMediaItemCollection (items: []))
        inQueue = false
    }

    func prepareToPlay () -> Bool {
        musicPlayer.currentPlaybackTime = 0
        return true
    }

    func play () {
        if !inQueue {
            setQueue ()

            musicPlayer.prepareToPlay ()
            musicPlayer.play ()

            // Start on middle copy. Skip to next to play the middle track in the queue.
            // We have a queue of three mediaitems.  By playing the middle item of the queue,
            // we have the ability to detect when the mpMusicPlayerController wants to shift to previous or next song.
            musicPlayer.skipToNextItem ()
            queuePositioningDone = false
        } else {
            musicPlayer.play ()
        }

        playbackState = .PlayingState
        lastObservedPlayerState = musicPlayer.playbackState
        startPlaybackTimer ()
    }

    func playAt (_ time: TimeInterval) {
        guard isNowPlayingItem () else {
            return
        }

        musicPlayer.currentPlaybackTime = time
    }

    func pause () {
        guard isNowPlayingItem () else { return }

        musicPlayer.pause ()
        
        playbackState = .PausedState
        lastObservedPlayerState = musicPlayer.playbackState
    }

    func stop () {
        if !isNowPlayingItem () {
            return
        }

        clearStopVariables ()
    }

    func isPlaying () -> Bool {
        return playbackState == .PlayingState
    }

    func currentTime () -> TimeInterval {
        guard isNowPlayingItem () else { return 0.0 }

        let currentTime = musicPlayer.currentPlaybackTime
        guard currentTime.isFinite, currentTime >= 0.0 else {
            AppLog.error ("⚠️ Invalid MusicPlayer current time: \(currentTime)")
            return 0.0
        }

        return currentTime
    }

    // Start the playback tracking with a timer
    private func startPlaybackTimer () {
        AppLog.info ("ApplicationMusicPlayer: Starting playbackTimer")
        if playbackTimer != nil { return }
        playbackTimer = Timer.scheduledTimer (timeInterval: 1.0, target: self, selector: #selector(timerCallback), userInfo: nil, repeats: true)
    }

    // Stop the playback tracking
    private func stopPlaybackTimer () {
        AppLog.info ("ApplicationMusicPlayer: Stopping playbackTimer")
        playbackTimer?.invalidate ()
        playbackTimer = nil
    }

    private func clearStopVariables () {
        if playbackState == .StoppedState { return }

        clearQueue ()
        stopPlaybackTimer ()

        playbackState = .StoppedState
        lastObservedPlayerState = .stopped
    }
    
    // MPMusicPlayerController does not provide playback related notifications.
    // We simulate the notifications by checking status thru' a timer.
    // Raise status events.
    @objc private func timerCallback () {
        let index = musicPlayer.indexOfNowPlayingItem
        if !queuePositioningDone {
            // Do not take any action until index is middleTrack.
            // Sometimes, applicationMusicPlayer takes some time to get to the middleTrack.
            // This is because is works asynchronously.
            if index == middleTrack {
                queuePositioningDone = true
            } else {
                return
            }
        }
        
        let currentTime = musicPlayer.currentPlaybackTime
        let duration = mediaItem.playbackDuration
        let playbackState = musicPlayer.playbackState

        // The 1.1 is a heuristic to catch the finishing of the item. Its .1 + the timerInterval of 1.0
        if duration > 0 && currentTime + 1.1 >= duration {
            AppLog.info ("ApplicationMusicPlayer: Track finished or finishing.")
            clearStopVariables ()
            FinishedPlayingNotifier.shared.raiseNotification ()
        } else if index < middleTrack {
            AppLog.info ("ApplicationMusicPlayer: Previous Track")
            clearStopVariables ()
            NotificationCenter.default.post (name: .musicControllerPlayPrevious, object: nil)
        } else if index > middleTrack {
            AppLog.info ("ApplicationMusicPlayer: Next Track")
            clearStopVariables ()
            NotificationCenter.default.post (name: .musicControllerPlayNext, object: nil)
        } else if playbackState == .paused && lastObservedPlayerState != .paused {
            AppLog.info ("ApplicationMusicPlayer: Pausing")
            lastObservedPlayerState = .paused
            NotificationCenter.default.post (name: .musicControllerPause, object: nil)
        } else if playbackState == .playing && lastObservedPlayerState != .playing {
            AppLog.info ("ApplicationMusicPlayer: Playing")
            lastObservedPlayerState = .playing
            NotificationCenter.default.post (name: .musicControllerPlay, object: nil)
        } else if playbackState == .interrupted && lastObservedPlayerState != .interrupted {
            AppLog.info ("ApplicationMusicPlayer: Interrupted`")
            lastObservedPlayerState = .interrupted
            NotificationCenter.default.post (name: .musicControllerInterrupted, object: nil)
        }
    }
}

#endif

public extension Notification.Name {
    static let musicControllerPlay = Notification.Name ("musicControllerPlay")
    static let musicControllerPause = Notification.Name ("musicControllerPause")
    static let musicControllerInterrupted = Notification.Name ("musicControllerInterrupted")
    static let musicControllerPlayNext = Notification.Name ("musicControllerPlayNext")
    static let musicControllerPlayPrevious = Notification.Name ("musicControllerPlayPrevious")
}

