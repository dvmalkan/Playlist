//
//  MediaControllerPlayableItem.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//

import MediaPlayer
import MyUtilLib

#if os(iOS)
// A PlayableItem that represents a audio item in the user's media library.
// The playable item represents an item that is in Apple Music's library (possibly downloaded).
// It is normally created if a MediaAudioPlayableItem cannot be created when the item does not have a valid URL.
// Such a playable item will be digitally (DRM) protected, which is why it does not have a URL.
// The playable item is played using an MPMusicPlayerController, which in turn is managed by MPMusicPlayerManager.
// The playable item is a sub-type of MediaPlayableItem which is available only on iOS.
@available(iOS 16, *)
public class MediaControllerPlayableItem: MediaPlayableItem {
    private let musicPlayerManager: MPMusicPlayerManager

    public override var userSource: PlayableLibrarySource { return .APPLE_MUSIC_LIBRARY }
    
    public override var isDRMProtected: Bool {
        get { return true }
    }

    deinit {
        musicPlayerManager.stop ()
    }
    
    public override init (playableKey: PlayableKey, mediaItem: MPMediaItem, playlistDb: PlaylistDb?) {
        self.musicPlayerManager = MPMusicPlayerManager (mediaItem: mediaItem)
        super.init (playableKey: playableKey, mediaItem: mediaItem, playlistDb: playlistDb)
    }
    
    public override func getProperty (property: PlayableProperty, getOriginal: Bool = false, forDisplay: Bool = false) -> String? {
        switch property {
        case .DateAdded:
            let date = mediaItem.dateAdded
            if forDisplay {
                return date.condensedString ()
            } else {
                return date.ISO8601Format ()
            }
        default:
            return super.getProperty (property: property)
        }
    }
        
    override public func prepareToPlay (playContext: PlayContext) throws {
            musicPlayerManager.prepareToPlay ()
        }

    override public func play (playContext: PlayContext, userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        NotificationCenter.default.post (name: .mpMusicPlayer, object: nil)   // notification name defined in PlayerType
        musicPlayerManager.play ()
    }
    
    override public func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings? = nil ) {
        musicPlayerManager.playAt (atTime)
    }
    
    override public func isPlaying (playContext: PlayContext) -> Bool {
        return musicPlayerManager.isPlaying ()
    }
    
    override public func pause (playContext: PlayContext, userInitiated: Bool) {
        musicPlayerManager.pause ()
    }
    
    override public func stop (playContext: PlayContext) {
        musicPlayerManager.stop ()
    }
    
    override public func getCurrentTime (playContext: PlayContext) -> TimeInterval {
        musicPlayerManager.currentTime ()
    }
} // MediaControllerPlayableItem
#endif

