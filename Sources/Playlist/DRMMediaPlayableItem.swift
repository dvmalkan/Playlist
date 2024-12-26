//
//  DRMMediaPLayableItem.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//

#if os(iOS)
import Foundation
import MediaPlayer
import SwiftUI
import AVKit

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
        let musicPlayer = MPMusicPlayerController.applicationMusicPlayer
        return musicPlayer
    }
    
    private func isNowPlayingItem () -> Bool {
        let musicPlayer = getMusicPlayer ()
        return mediaItem == musicPlayer.nowPlayingItem
    }
    
    override public func play () {
        let musicPlayer = getMusicPlayer ()
        
        if !inQueue {
            let mediaItemCollection = MPMediaItemCollection (items: [mediaItem])
            musicPlayer.setQueue (with: mediaItemCollection)
            inQueue = true
        }
        musicPlayer.play ()
        itemState = .playing

        startPlaybackTimer ()
    }
    
    override public func playAt (atTime: Double) {
        let musicPlayer = getMusicPlayer ()
        
        musicPlayer.currentPlaybackTime = atTime
    }
    
    override public func isPlaying () -> Bool {
        return itemState == .playing
    }
    
    override public func pause () {
        if !isNowPlayingItem () { return }
        let musicPlayer = getMusicPlayer ()
        musicPlayer.pause ()
        itemState = .paused
    }
    
    override public func stop () {
        if !isNowPlayingItem () { return }
        let musicPlayer = getMusicPlayer ()
        musicPlayer.stop ()
        inQueue = false
        itemState = .paused
        
        stopPlaybackTimer ()
    }
    
    override public func getCurrentTime () -> TimeInterval {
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
        playbackTimer = Timer.scheduledTimer (timeInterval: 1.0, target: self, selector: #selector (updatePlaybackTime), userInfo: nil, repeats: true)
    }

    // Stop the playback tracking
    private func stopPlaybackTimer () {
        playbackTimer?.invalidate ()
        playbackTimer = nil
    }

    // Update the current playback time manually
    @objc private func updatePlaybackTime () {
        let musicPlayer = getMusicPlayer ()
        let currentTime = musicPlayer.currentPlaybackTime
        let duration = self.getDuration()
        
        // Example: Update UI with current time and total duration
        // print ("Current Time: \(currentTime) / Duration: \(duration)")
        
        // The 1.5 is a heuristic to catch the finishing of the item. Its .5 + the timerInterval of 1.0
        if currentTime + 1.5 >= duration {
            print("Track finished or finishing.")
            stopPlaybackTimer ()  // Stop the timer if the track is finished
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
            inQueue = false
            itemState = .stopped
        }
    }
}
#endif
