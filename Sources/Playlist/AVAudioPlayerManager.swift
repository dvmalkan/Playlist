//
//  AVAudioPlayerManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//

import AVKit
import MyUtilLib

@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class AVAudioPlayerManager {
    private let fileURL: URL
    private var audioPlayer: AVAudioPlayer?
    private var audioPlayerHandler: AVAudioPlayerHandler?
    
    init (fileURL: URL) {
        self.fileURL = fileURL
        self.audioPlayer = nil  // We create an audioPlayer instance only when required
        self.audioPlayerHandler = nil
    }
    
    private func registerHandler () {
        if self.audioPlayer == nil {
            return
        }
        
        self.audioPlayerHandler = AVAudioPlayerHandler ()
        self.audioPlayer!.delegate = self.audioPlayerHandler
    }
    
    public static func createAVAudioPlayer (fileURL: URL) -> AVAudioPlayer? {
        do {
            let player = try AVAudioPlayer (contentsOf: fileURL)
            return player
        } catch {
            AppLog.error ("Cannot create Audio player")
            return nil
        }
    }
    
    public func play () {
        if self.audioPlayer == nil {
            guard let audioPlayer = AVAudioPlayerManager.createAVAudioPlayer (fileURL: fileURL) else {
                AppLog.error ("Cannot get Audio Player")
                return
            }
            self.audioPlayer = audioPlayer
            registerHandler ()
            
            audioPlayer.prepareToPlay ()
        }
        
        NotificationCenter.default.post (name: .avAudioPlayer, object: nil)   // notification name defined in PlayerType
        self.audioPlayer?.play ()
    }
    
    public func playAt (atTime: Double) {
        self.audioPlayer?.currentTime = atTime
    }
    
    public func isPlaying () -> Bool {
        guard let audioPlayer = self.audioPlayer else { return false }
        return audioPlayer.isPlaying
    }
    
    public func pause () {
        self.audioPlayer?.pause ()
    }
    
    public func stop () {
        self.audioPlayer?.stop ()
            
        // On stopping,discard the audioPlayer. This ensures that audioplayer objects do not proliferate.
        // If the Playable is played again, then a new audioplayer object is created.
        self.audioPlayer?.delegate = nil
        self.audioPlayer = nil
    }
    
    public func getCurrentTime () -> TimeInterval {
        if self.audioPlayer != nil {
            return self.audioPlayer!.currentTime
        }
    return 0
    }
}
