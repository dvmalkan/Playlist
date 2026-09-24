//
//  AVAudioPlayerManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 12/26/24.
//

import AVKit
import MyUtilLib

@available(macOS 13.0, *)
@available(iOS 16.0, *)
public class AVAudioPlayerManager: @MainActor AVFileURLAudio {
    private let fileURL: URL
    private var audioPlayer: AVAudioPlayer?
    private var audioPlayerHandler: AVAudioPlayerHandler?
    
    init (fileURL: URL) {
        self.fileURL = fileURL
        self.audioPlayer = nil  // We create an audioPlayer instance only when required
        self.audioPlayerHandler = nil
    }
    
    @MainActor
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
    
    public func prepareToPlay (playContext: PlayContext) throws {
    }
    
    @MainActor
    public func play (playContext: PlayContext, audioSettings: AudioSettings?) {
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
    
    public func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings?) {
        self.audioPlayer?.currentTime = atTime
    }
    
    public func isPlaying (playContext: PlayContext) -> Bool {
        guard let audioPlayer = self.audioPlayer else { return false }
        return audioPlayer.isPlaying
    }
    
    public func pause (playContext: PlayContext, userInitiated: Bool) {
        self.audioPlayer?.pause ()
    }
    
    public func stop (playContext: PlayContext) {
        self.audioPlayer?.stop ()
            
        // On stopping,discard the audioPlayer. This ensures that audioplayer objects do not proliferate.
        // If the Playable is played again, then a new audioplayer object is created.
        self.audioPlayer?.delegate = nil
        self.audioPlayer = nil
    }
    
    public func getCurrentTime (playContext: PlayContext) -> TimeInterval {
        guard let audioPlayer = self.audioPlayer else { return 0.0 }

        let currentTime = audioPlayer.currentTime

        guard currentTime.isFinite, currentTime >= 0.0 else {
            AppLog.error ("⚠️ Invalid AVAudioPlayer current time: \(currentTime)")
            return 0.0
        }

        return currentTime
    }
}
