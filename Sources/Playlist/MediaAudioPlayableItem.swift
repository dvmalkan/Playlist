//
//  UserMediaPlayableItem.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//
import MediaPlayer
import MyUtilLib

#if os(iOS)

// A UserPlayableItem that represents an audio item in the user's media library.
// The Item is played using an AVAudioPlayer (of AVAudioPlayerManager), and thus needs to have an URL.
@available(iOS 16, *)
public class MediaAudioPlayableItem: MediaPlayableItem {
    public override var userSource: PlayableLibrarySource { return .APPLE_USER_LIBRARY }
    // private var audioPlayerManager: AVAudioPlayerManager
    private var audioPlayerManager: AVAudioEnginePlayerManager

    public override init (playableKey: PlayableKey, mediaItem: MPMediaItem, playlistDb: PlaylistDb?) {
        let url = mediaItem.value (forProperty: MPMediaItemPropertyAssetURL) as? URL
        self.audioPlayerManager = AVAudioEnginePlayerManager (fileURL: url!)
        super.init (playableKey: playableKey, mediaItem: mediaItem, playlistDb: playlistDb)
    }
    
    override public func prepareToPlay () -> Bool {
        return self.audioPlayerManager.prepareToPlay ()
    }
    
    override public func play (userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        self.audioPlayerManager.play (userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    override public func playAt (atTime: Double, audioSettings: AudioSettings? = nil) {
        self.audioPlayerManager.playAt (atTime: atTime, audioSettings: audioSettings)
    }
    
    override public func isPlaying () -> Bool {
        return self.audioPlayerManager.isPlaying ()
    }
    
    override public func pause (userInitiated: Bool) {
        self.audioPlayerManager.pause (userInitiated: userInitiated)
    }
    
    override public func stop () {
        self.audioPlayerManager.stop ()
    }
    
    override public func getCurrentTime () -> TimeInterval {
        return self.audioPlayerManager.getCurrentTime ()
    }
}

#endif
