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
// The audio item represents an audio data item that may have be in Apple Music's library (possibly downloaded).
// Such an audio item can be digitally protected, if so then it may not have a URL.
// The Item is played using an MPMusicPlayerController.
// The Item is a sub-type of MediaPlayableItem which is available only on iOS.
@available(iOS 16, *)
public class MediaControllerPlayableItem: MediaPlayableItem {
    private let musicPlayerManager: MPMusicPlayerManager

    public override var userSource: PlayableLibrarySource { return .APPLE_USER_LIBRARY }
    
    deinit {
        musicPlayerManager.stop ()
    }
    
    public override init (playableKey: PlayableKey, mediaItem: MPMediaItem, playlistDb: PlaylistDb?) {
        self.musicPlayerManager = MPMusicPlayerManager (mediaItem: mediaItem)
        super.init (playableKey: playableKey, mediaItem: mediaItem, playlistDb: playlistDb)
    }
    
    public override func getProperty (property: PlayableProperty) -> String? {
        switch property {
        // For a DRM PlayableItem, return dateAdded as the CreateTime.
        case .CreateTime:
            let date = mediaItem.dateAdded
            return date.ISO8601Format ()
        default:
            return super.getProperty (property: property)
        }
    }
        
    override public func prepareToPlay (playContext: PlayContext) -> Bool {
            return musicPlayerManager.prepareToPlay ()
        }

    override public func play (playContext: PlayContext, userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        NotificationCenter.default.post (name: .mediaPlayer, object: nil)   // notification name defined in PlayerType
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
}
#endif

public extension Notification.Name {
    static let mediaControllerPlay = Notification.Name ("mediaControllerPlay")
    static let mediaControllerPause = Notification.Name ("mediaControllerPause")
    static let mediaControllerPlayNext = Notification.Name ("mediaControllerPlayNext")
    static let mediaControllerPlayPrevious = Notification.Name ("mediaControllerPlayPrevious")
}

