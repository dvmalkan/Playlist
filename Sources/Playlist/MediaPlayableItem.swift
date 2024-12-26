//
//  MediaPlayable.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/11/24.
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

// A PlayableItem that represents an audio item in the user's media library  (manually downloaded audio data).
// The Item is based on MPMediaItem which is available only on iOS.
@available(iOS 15, *)
public class MediaPlayableItem: PlayableItem {
    var mediaItem: MPMediaItem
    var inQueue = false
    var itemState: MediaItemState = .stopped
    var playbackTimer: Timer?

    override var url: URL? {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        let isProtected = mediaItem.value (forKey: MPMediaItemPropertyHasProtectedAsset) as! NSNumber?
        if url == nil {
            if isProtected! == 1 {
                print ("url is nil & is Protected")
            } else {
                print ("url is nil, is not protected: \(isProtected)")
            }
        }
        return url
    }
    
    public init (name: String, mediaItem: MPMediaItem) {
        self.mediaItem = mediaItem
        super.init (name: name)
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
    
    override public func getDuration () -> TimeInterval {
        guard let duration = mediaItem.value (forProperty: MPMediaItemPropertyPlaybackDuration) as? NSNumber else { return 0 }
        return TimeInterval (duration)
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
    
    public override func getUIImage () -> UIImage? {
        guard let artwork = mediaItem.artwork else { return nil }
        return artwork.image (at: CGSize (width: 40, height: 40))
    }
    
    public override func getImage () -> Image {
        guard let uiImage = self.getUIImage () else { return PlayableItem.getDefaultImage ()}
        return Image (uiImage: uiImage)
    }
    
    public override func getProperty (property: PlayableProperty?) -> String? {
        guard let property = property else { return nil }
        
        switch property {
        case .Album:
            return mediaItem.albumTitle
        case .Artist:
            return mediaItem.artist
        case .AlbumArtist:
            return mediaItem.albumArtist
        case .Composer:
            return mediaItem.composer
        case .Genre:
            return mediaItem.genre
        case .Language:
            return nil // not supported by MPMediaItem
        case .Name:
            return name
        case .Title:
            return mediaItem.title
        case .Track:
            return String (mediaItem.albumTrackNumber)
        case .Year:
            guard let itemYearNumber = mediaItem.value (forProperty: "year") as? NSNumber else { return nil }
            return "\(itemYearNumber)"
        }
    }
    
    // Override to do nothing. All common properties are gotten out of MPMediaItem .. set method "getProperty"
    public override func loadMetadata () { }
}
#endif

// Get all music items that are stored on the device's user library.
#if os(iOS)
@available(iOS 15, *)
public func loadAllMediaPlaylistFromUserLibrary () -> StaticPlaylist {
    var playableList = [Playable] ()
    
    // let songs = MPMediaQuery.songs ()
    let songs = MPMediaQuery ()
    // A collection of MPMediaItem instances (https://developer.apple.com/documentation/mediaplayer/mpmediaitem)
    let items = songs.items
    
    if items == nil {
        print ("No songs founds on device")
        return StaticPlaylist (name: ALL_PLAYLIST_NAME, isReadOnly: true, playables: playableList)
        
    }
    
    for item in items! {
        let mediaType = item.mediaType
        if (mediaType != MPMediaType.music) { // Can use anyAudio too .. for later when we support podcasts, etc.
            continue
        }
        
        let name = item.title
        let playableItem = MediaPlayableItem (name:name!, mediaItem: item)
        let playable = Playable (playableItem: playableItem)
        playableList.append (playable)
    }
    return StaticPlaylist (name: ALL_PLAYLIST_NAME, isReadOnly: true, playables: playableList)
}

#endif
