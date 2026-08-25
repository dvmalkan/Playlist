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
// The Item is typically played using an AVAudioFile+AVAudioEngine and thus needs to have an URL.
// The Item can also be played using the ApplicationMusicPlayer should the AVAudioEngine not start. This happens in certain
// edge cases when the App is running in the background.
@available(iOS 16, *)
public class MediaAudioPlayableItem: MediaPlayableItem {
    public override var userSource: PlayableLibrarySource { return .APPLE_USER_LIBRARY }
    private var audioFileManager: AVAudioFileManager
    private var musicPlayerManager: MPMusicPlayerManager
    private var switchToMusicPlayerManager: Bool

    public init (playableKey: PlayableKey, mediaItem: MPMediaItem, url: URL, playlistDb: PlaylistDb?) {
        self.audioFileManager = AVAudioFileManager (fileURL: url)
        self.musicPlayerManager = MPMusicPlayerManager (mediaItem: mediaItem)
        self.switchToMusicPlayerManager = false
        super.init (playableKey: playableKey, mediaItem: mediaItem, playlistDb: playlistDb)
    }
    
    override public func prepareToPlay (playContext: PlayContext) -> Bool {
        self.switchToMusicPlayerManager = false
        do {
            try audioFileManager.prepareToPlay (playContext: playContext)
            return true
        } catch {
            switch error {
            case ErrorAVAudioFilePrepare.AudioFileFailure: // If the audioFile could not be created, then do not try to switch to MusicPlayer here.
                return false
            case ErrorAVAudioFilePrepare.AudioEngineFailure:
                self.switchToMusicPlayerManager = true
                return musicPlayerManager.prepareToPlay ()
            default:
                return false
            }
        }
    }
    
    override public func play (playContext: PlayContext, userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        if switchToMusicPlayerManager {
            musicPlayerManager.play ()
        } else {
            audioFileManager.play (playContext: playContext, audioSettings: audioSettings)
        }
    }
    
    override public func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings? = nil) {
        if switchToMusicPlayerManager {
            musicPlayerManager.playAt (atTime)
        } else {
            audioFileManager.playAt (playContext: playContext, atTime: atTime, audioSettings: audioSettings)
        }
    }
    
    override public func isPlaying (playContext: PlayContext) -> Bool {
        if switchToMusicPlayerManager {
            return musicPlayerManager.isPlaying ()
        } else {
            return audioFileManager.isPlaying (playContext: playContext)
        }
    }
    
    override public func pause (playContext: PlayContext, userInitiated: Bool) {
        if switchToMusicPlayerManager {
            musicPlayerManager.pause ()
        } else {
            audioFileManager.pause (playContext: playContext, userInitiated: userInitiated)
        }
    }
    
    override public func stop (playContext: PlayContext) {
        if switchToMusicPlayerManager {
            musicPlayerManager.stop ()
        } else {
            audioFileManager.stop (playContext: playContext)
        }
    }
    
    override public func getCurrentTime (playContext: PlayContext) -> TimeInterval {
        if switchToMusicPlayerManager {
            return musicPlayerManager.currentTime ()
        } else {
            return audioFileManager.getCurrentTime (playContext: playContext)
        }
    }
} // MediaAudioPlayableItem

#endif
