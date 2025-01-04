//
//  DRMMediaPlayableItem.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//

#if os(iOS)
import MediaPlayer

enum MediaItemState {
    case playing
    case paused
    case stopped
}

// A PlayableItem that represents an audio item in the user's media library.
// The audio item represents an audio data item may have be in Apple Music's library (possibly downloaded).
// Such an audio item is expected to be digitally protected. The key test for such an item, is that it does
// not have a URL.
// The Item is a sub-type of MediaPlayableItem which is available only on iOS.
@available(iOS 15, *)
public class DRMMediaPlayableItem: MediaPlayableItem {
    var inQueue = false
    var itemState: MediaItemState = .stopped
    var playbackTimer: Timer?
    let middleTrack = 1
    
    // The URL of a DRMMediaPlayableItem is always nil
    override var url: URL? {
        return nil
    }
    
    private func getMusicPlayer () -> MPMusicPlayerController {
        // If changing from applicationMusicPlayer, make sure to make the same change in PlayerContext.
        let musicPlayer = MPMusicPlayerController.applicationMusicPlayer
        return musicPlayer
    }
    
    private func isNowPlayingItem () -> Bool {
        let musicPlayer = getMusicPlayer ()
        return mediaItem == musicPlayer.nowPlayingItem
    }
    
    // Setup a queue of three "mediaitems". This allows us to detect when the user hits next or previous in
    // the nowPlaying view. The timer function below, taps the current mediaItem playing, to figure out if
    // the user has hit next or previous in nowPlaying view. The reason we have to do this is that the mpMusicPlayerController
    // takes over the nowPlaying view and does not provide any notifications on state change. The timer function below
    // regenerates the necessary notifications by continuously polling the state of mediaitem that is playing.
    private func setQueue () {
        let musicPlayer = getMusicPlayer ()
        let mediaItemCollection = MPMediaItemCollection (items: [mediaItem, mediaItem, mediaItem])
        musicPlayer.setQueue (with: mediaItemCollection)
        inQueue = true
    }
    
    private func clearQueue () {
        let musicPlayer = getMusicPlayer ()
        let mediaItemCollection = MPMediaItemCollection (items: [])
        
        musicPlayer.setQueue (with: mediaItemCollection)
                             
        inQueue = false
    }
    
    override public func play (playerContext: PlayerContext?) {
        playerContext?.set (playerType: .MediaPlayer)
        
        let musicPlayer = getMusicPlayer ()
        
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
        
        startPlaybackTimer ()
    }
    
    override public func playAt (atTime: Double, playerContext: PlayerContext? = nil) {
        playerContext?.set (playerType: .MediaPlayer)
        
        let musicPlayer = getMusicPlayer ()
        
        musicPlayer.currentPlaybackTime = atTime
    }
    
    override public func isPlaying (playerContext: PlayerContext? = nil) -> Bool {
        playerContext?.set (playerType: .MediaPlayer)
        
        return itemState == .playing
    }
    
    override public func pause (playerContext: PlayerContext? = nil) {
        playerContext?.set (playerType: .MediaPlayer)
        
        if !isNowPlayingItem () { return }
        let musicPlayer = getMusicPlayer ()
        musicPlayer.pause ()
        itemState = .paused
    }
    
    private func stop () {
        stopPlaybackTimer ()
        clearQueue ()
        itemState = .stopped
    }
    
    override public func stop (playerContext: PlayerContext? = nil) {
        playerContext?.set (playerType: .MediaPlayer)
        
        if !isNowPlayingItem () { return }
        
        self.stop ()
    }
    
    override public func getCurrentTime (playerContext: PlayerContext? = nil) -> TimeInterval {
        playerContext?.set (playerType: .MediaPlayer)
        
        if !isNowPlayingItem () {
            print ("Current Time, returning 0")
            return 0
        }
        
        let musicPlayer = getMusicPlayer ()
        return musicPlayer.currentPlaybackTime
    }
    
    // Start the playback tracking with a timer
    private func startPlaybackTimer () {
        if playbackTimer != nil { return }
        playbackTimer = Timer.scheduledTimer (timeInterval: 1.0, target: self, selector: #selector (timerCallback), userInfo: nil, repeats: true)
    }
    
    // Stop the playback tracking
    private func stopPlaybackTimer () {
        playbackTimer?.invalidate ()
        playbackTimer = nil
    }
    
    // Raise status events.
    @objc private func timerCallback () {
        let musicPlayer = getMusicPlayer ()
        let currentTime = musicPlayer.currentPlaybackTime
        let index = musicPlayer.indexOfNowPlayingItem
        let duration = self.getDuration ()
        let playbackState = musicPlayer.playbackState
        
        // The 1.5 is a heuristic to catch the finishing of the item. Its .5 + the timerInterval of 1.0
        if currentTime + 1.5 >= duration {
            print ("Track finished or finishing.")
            self.stop ()
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
        } else if index < self.middleTrack { // Previous Track
            // print ("Previous Track")
            self.stop ()
            NotificationCenter.default.post (name: .playPrevious, object: nil)
        } else if index > self.middleTrack { // Next Track
            // print ("Next Track")
            self.stop ()
            NotificationCenter.default.post (name: .playNext, object: nil)
        } else if playbackState == .paused && self.itemState == .playing {
            print ("Pausing")
            NotificationCenter.default.post (name: .pause, object: nil)
        } else if playbackState == .playing && self.itemState == .paused {
            print ("Playing")
            NotificationCenter.default.post (name: .play, object: nil)
        }
    }
}

extension Notification.Name {
    static let play = Notification.Name ("play")
    static let pause = Notification.Name ("pause")
    static let playNext = Notification.Name ("playNext")
    static let playPrevious = Notification.Name ("playPrevious")
}
#endif
