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
// The audio item represents a DRM Protected audio data that may have been downloaded by Apple Music.
// The Item is a sub-type of MediaPlayableItem which is available only on iOS.
@available(iOS 15, *)
public class DRMMediaPlayableItem: MediaPlayableItem {
    var inQueue = false
    var itemState: MediaItemState = .stopped
    var playbackTimer: Timer?
    
    // The URL of a DRMMediaPlayableItem is always nil
    override var url: URL? {
        return nil
    }
    
    private func getMusicPlayer () -> MPMusicPlayerController {
        let musicPlayer = MPMusicPlayerController.applicationQueuePlayer
        return musicPlayer
    }
    
    private func isNowPlayingItem () -> Bool {
        let musicPlayer = getMusicPlayer ()
        return mediaItem == musicPlayer.nowPlayingItem
    }
    
    private func setQueue () {
        let musicPlayer = getMusicPlayer ()
        let mediaItemCollection = MPMediaItemCollection (items: [mediaItem, mediaItem, mediaItem])
        musicPlayer.setQueue (with: mediaItemCollection)
        inQueue = true
    }
    
    private func clearQueue () {
        let musicPlayer = getMusicPlayer ()
        musicPlayer.stop ()
        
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
    
    override public func stop (playerContext: PlayerContext? = nil) {
        playerContext?.set (playerType: .MediaPlayer)
        
        if !isNowPlayingItem () { return }
        let musicPlayer = getMusicPlayer ()
        musicPlayer.stop ()
        clearQueue ()
        itemState = .stopped
        
        stopPlaybackTimer ()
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
            stopPlaybackTimer ()  // Stop the timer if the track is finished
            clearQueue ()
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
        } else if index == 0 {
            print ("Previous Track")
            NotificationCenter.default.post (name: .playPrevious, object: nil)
        } else if index == 2 {
            print ("Next Track")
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
