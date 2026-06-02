//
//  MediaControllerPlayableItem.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//

import MediaPlayer
import MyUtilLib

#if os(iOS)
// Like MPMusicPlaybackState, but with only three states.
enum MediaItemState {
    case playing
    case paused
    case stopped
}

// A PlayableItem that represents a audio item in the user's media library.
// The audio item represents an audio data item that may have be in Apple Music's library (possibly downloaded).
// Such an audio item can be digitally protected, if so then it may not have a URL.
// The Item is played using an MPMusicPlayerController.
// The Item is a sub-type of MediaPlayableItem which is available only on iOS.
@available(iOS 15, *)
public class MediaControllerPlayableItem: MediaPlayableItem {
    private var inQueue = false
    private var itemState: MediaItemState = .stopped
    private var playbackTimer: Timer?
    private let middleTrack = 1
    private var didRegisterNotifications = false
    private var lastObservedPlaybackState: MPMusicPlaybackState = .stopped

    private var musicPlayer: MPMusicPlayerController { MPMusicPlayerController.applicationMusicPlayer }

    deinit {
        self.clearStopVariables ()
    }
    
    public override init (name: String, itemType: String, mediaItem: MPMediaItem, playlistDb: PlaylistDb?) {
        // let type = Self.isDRM (mediaItem: mediaItem) ? "Apple Music" : "User Library"
        super.init (name: name, itemType: itemType, mediaItem: mediaItem, playlistDb: playlistDb)
    }
    
    // If isDRM returns true, then the mediaItem is definitely a DRM item. But if it returns false,then it doesn't necessarily
    // imply that the item is not a DRM item. Unfortunately there isn't a good way to correctly return false, without doing
    // an expensive test. (see comment below).
    public static func isDRM (mediaItem: MPMediaItem) -> Bool {
        if mediaItem.hasProtectedAsset { return true }
        
        guard let assetUrl = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL else { return true }
        
        // TBD: To Review: The following line is an expensive test. It also crashes for large datasets
        // if AVAudioPlayerManager.createAVAudioPlayer (fileURL: assetURL) == nil {
            // return true
        // }
        
        return false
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
        let mediaItemCollection = MPMediaItemCollection (items: [mediaItem, mediaItem, mediaItem])
        musicPlayer.setQueue (with: mediaItemCollection)
        inQueue = true
    }
    
    private func clearQueue () {
        musicPlayer.stop ()
        let mediaItemCollection = MPMediaItemCollection (items: [])
        musicPlayer.setQueue (with: mediaItemCollection)
        inQueue = false
    }
    
    @objc func nowPlayingChanged () {
        AppLog.info ("MediaController: Got notification - nowPlayingChange")
        if !isNowPlayingItem () {
            clearStopVariables ()
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
        }
    }
    
    override public func prepareToPlay () -> Bool {
        musicPlayer.currentPlaybackTime = 0
        return true
    }
    
    override public func play (userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        if !didRegisterNotifications {
            musicPlayer.beginGeneratingPlaybackNotifications ()
            NotificationCenter.default.addObserver (self, selector: #selector(nowPlayingChanged), name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: musicPlayer)
            didRegisterNotifications = true
        }

        NotificationCenter.default.post (name: .mediaPlayer, object: nil)   // notification name defined in PlayerType
        if !inQueue {
            setQueue ()
            musicPlayer.play ()
            // Skip to next to play the middle track in the queue.
            // We have a queue of three mediaitems.  By playing the middle item of the queue,
            // we have the ability to detect when the mpMusicPlayerController wants to shift to previous or next song.
            musicPlayer.skipToNextItem ()
        } else {
            musicPlayer.play ()
        }
        itemState = .playing
        lastObservedPlaybackState = musicPlayer.playbackState
        
        startPlaybackTimer ()
    }
    
    override public func playAt (atTime: Double, audioSettings: AudioSettings? = nil) {
        musicPlayer.currentPlaybackTime = atTime
    }
    
    override public func isPlaying () -> Bool {
        return itemState == .playing
    }
    
    override public func pause (userInitiated: Bool) {
        if !isNowPlayingItem () { return }
        musicPlayer.pause ()
        itemState = .paused
        lastObservedPlaybackState = musicPlayer.playbackState
    }
    
    private func clearStopVariables (thruTimer: Bool = false) {
        if self.itemState == .stopped { return }
        
        clearQueue ()
        stopPlaybackTimer ()
        itemState = .stopped
        lastObservedPlaybackState = .stopped
        if didRegisterNotifications {
            NotificationCenter.default.removeObserver (self, name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: musicPlayer)
            musicPlayer.endGeneratingPlaybackNotifications ()
            didRegisterNotifications = false
        }
        if !thruTimer {
            AppLog.info ("MediaController: Forcing finishedPlaying, even though it is not detected.")
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
        }
    }
    
    override public func stop () {
        if !isNowPlayingItem () { return }
        
        self.clearStopVariables ()
    }
    
    override public func getCurrentTime () -> TimeInterval {
        if !isNowPlayingItem () {
            // If not nowPlaying Item, then return 0
            return 0
        }
        
        return musicPlayer.currentPlaybackTime
    }
    
    // Start the playback tracking with a timer
    private func startPlaybackTimer () {
        AppLog.info ("MediaController - Starting playbackTimer")
        if playbackTimer != nil { return }
        playbackTimer = Timer.scheduledTimer (timeInterval: 1.0, target: self, selector: #selector(timerCallback), userInfo: nil, repeats: true)
    }
    
    // Stop the playback tracking
    private func stopPlaybackTimer () {
        AppLog.info ("MediaController - Stopping playbackTimer")
        playbackTimer?.invalidate ()
        playbackTimer = nil
    }
    
    // MPMusicPlayerController does not provide playback related notifications.
    // We simulate the notifications by checking status thru' a timer.
    // Raise status events.
    @objc private func timerCallback () {
        let currentTime = musicPlayer.currentPlaybackTime
        let index = musicPlayer.indexOfNowPlayingItem
        let duration = self.getDuration ()
        let playbackState = musicPlayer.playbackState

        // The 1.1 is a heuristic to catch the finishing of the item. Its .1 + the timerInterval of 1.0
        if duration > 0 && currentTime + 1.1 >= duration {
            AppLog.info ("MediaController: Track finished or finishing.")
            self.clearStopVariables (thruTimer: true)
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
        } else if index < self.middleTrack { // Previous Track
            AppLog.info ("MediaController: Previous Track")
            self.clearStopVariables (thruTimer: true)
            NotificationCenter.default.post (name: .mediaControllerPlayPrevious, object: nil)
        } else if index > self.middleTrack { // Next Track
            AppLog.info ("MediaController: Next Track")
            self.clearStopVariables (thruTimer: true)
            NotificationCenter.default.post (name: .mediaControllerPlayNext, object: nil)
        } else if playbackState == .paused && lastObservedPlaybackState != .paused {
            AppLog.info ("MediaController: Pausing")
            lastObservedPlaybackState = .paused
            NotificationCenter.default.post (name: .mediaControllerPause, object: nil)
        } else if playbackState == .playing && lastObservedPlaybackState != .playing {
            AppLog.info ("MediaController: Playing")
            lastObservedPlaybackState = .playing
            NotificationCenter.default.post (name: .mediaControllerPlay, object: nil)
        }
    }
}
#endif

public extension Notification.Name {
    static let mediaControllerPlay = Notification.Name ("mediaControllerPlay")
    static let mediaControllerPause = Notification.Name ("mediaControllerPause")
    static let mediaControllerPlayNext = Notification.Name ("mediaControllerPlayNext")
    static let mediaControllerPlayPrevious = Notification.Name ("mediaControllerPlayPrevious")
}

