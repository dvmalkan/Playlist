//
//  PlayerContext.swift
//  Playlist
//
//  Created by Deepak Malkan on 1/1/25.
//

import AVFoundation
import MediaPlayer

public enum PlayerType {
    case AudioPlayer
    case MediaPlayer
    case Unknown
}

// PlayerContext is main use is to enable switching from MPMusicPlayerController (MediaPlayer type) to AVAudioPlayer.
// We need to specifically stop the MPMusicPlayerController before re-initiating AVAudioPlayer.
// The logic to switch largely works, except when the app is in background mode. In this case, the MPMusicPlayerController does
// not seem to cede control until the app is returns to the foreground. Current behavior is that the music player stops playing and
// the user needs to hit play button again.
public class PlayerContext {
    public private(set) var playerType: PlayerType = .Unknown
    
    private func stopMPMusicPlayerController () {
        // Make sure that the music player stopped is the same as that used by DRMMdediaPlayerItem.
        MPMusicPlayerController.applicationQueuePlayer.stop ()
    }

    private func activateAVAudioPlayer() {
        // Add a delay to ensure the previous audio session is fully deactivated before configuring the new one
        do {
            // Configure audio session for background audio
            let audioSession = AVAudioSession.sharedInstance ()
            // try audioSession.setCategory (.playback, mode: .default)
            try audioSession.setActive (true)
            
            print ("Audio session activated for AVAudioPlayer")
        } catch {
            print ("Error configuring audio session for AVAudioPlayer: \(error.localizedDescription)")
        }
    }

    public func set (playerType: PlayerType) {
        if self.playerType == playerType { return }
        
        if playerType == .AudioPlayer {
            stopMPMusicPlayerController ()
            // activateAVAudioPlayer ()
        
        } else if self.playerType == .AudioPlayer {
            // let audioSession = AVAudioSession.sharedInstance ()
            // try? audioSession.setActive (false)
        }
        self.playerType = playerType
    }
}
