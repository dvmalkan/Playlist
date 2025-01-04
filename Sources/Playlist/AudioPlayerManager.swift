//
//  AudioPlayer.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//

import AVKit

public class AudioPlayerManager {
    private let fileURL: URL
    private var audioPlayer: AVAudioPlayer?
    private var audioPlayerHandler: AudioPlayerHandler?
    
    init (fileURL: URL) {
        self.fileURL = fileURL
        self.audioPlayer = nil  // We create an audioPlayer instance only when required
        self.audioPlayerHandler = nil
    }
    
    func registerHandler () {
        if self.audioPlayer == nil {
            return
        }
        
        self.audioPlayerHandler = AudioPlayerHandler ()
        self.audioPlayer!.delegate = self.audioPlayerHandler
    }
    
    public static func createAVAudioPlayer (fileURL: URL) -> AVAudioPlayer? {
        do {
            let player = try AVAudioPlayer (contentsOf: fileURL)
            return player
        } catch {
            print ("Cannot create Audio player")
            return nil
        }
    }
    
    public func play (playerContext: PlayerContext? = nil) {
        if self.audioPlayer == nil {
            guard let audioPlayer = AudioPlayerManager.createAVAudioPlayer (fileURL: fileURL) else {
                debugPrint("Cannot get Audio Player")
                return
            }
            playerContext?.set (playerType: .AudioPlayer)
            
            self.audioPlayer = audioPlayer
            registerHandler ()
            
            audioPlayer.prepareToPlay ()
        }
        self.audioPlayer?.play ()
    }
    
    public func playAt (atTime: Double, playerContext: PlayerContext? = nil) {
        playerContext?.set (playerType: .AudioPlayer)
        
        self.audioPlayer?.currentTime = atTime
    }
    
    public func isPlaying (playerContext: PlayerContext? = nil) -> Bool {
        playerContext?.set (playerType: .AudioPlayer)
        return self.audioPlayer != nil && self.audioPlayer!.isPlaying
    }
    
    public func pause (playerContext: PlayerContext? = nil) {
        playerContext?.set (playerType: .AudioPlayer)
        self.audioPlayer?.pause ()
    }
    
    public func stop (playerContext: PlayerContext? = nil) {
        playerContext?.set (playerType: .AudioPlayer)
        self.audioPlayer?.stop ()
            
        // On stopping,discard the audioPlayer. This ensures that audioplayer objects do not proliferate.
        // If the Playable is played again, then a new audioplayer object is created.
        self.audioPlayer?.delegate = nil
        self.audioPlayer = nil
    }
    
    public func getCurrentTime (playerContext: PlayerContext? = nil) -> TimeInterval {
        playerContext?.set (playerType: .AudioPlayer)
        if self.audioPlayer != nil {
            return self.audioPlayer!.currentTime
        }
    return 0
    }
}
