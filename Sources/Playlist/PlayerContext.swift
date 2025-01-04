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

public class PlayerContext {
    public private(set) var playerType: PlayerType = .Unknown
    
    private func stopMPMusicPlayerController () {
        // Stop the MPMusicPlayerController if it is playing
        MPMusicPlayerController.applicationQueuePlayer.stop ()

        // Deactivate the audio session used by MPMusicPlayerController
        do {
            let audioSession = AVAudioSession.sharedInstance ()
            try audioSession.setActive (false, options: .notifyOthersOnDeactivation)
            print ("MPMusicPlayerController stopped and audio session deactivated.")
        } catch {
            print ("Error deactivating audio session: \(error.localizedDescription)")
        }
    }
    

    private func configureAudioSessionForAVAudioPlayer() {
        // Add a delay to ensure the previous audio session is fully deactivated before configuring the new one
        DispatchQueue.main.asyncAfter (deadline: .now() + 1.0) { // 500 milliseconds delay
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
    }

    public func set (playerType: PlayerType) {
        if self.playerType == playerType { return }
        
        if playerType == .AudioPlayer {
            stopMPMusicPlayerController ()
            configureAudioSessionForAVAudioPlayer ()
        
        } else if self.playerType == .AudioPlayer {
            let audioSession = AVAudioSession.sharedInstance ()
            try? audioSession.setActive (false)
        }
        self.playerType = playerType
    }
}
