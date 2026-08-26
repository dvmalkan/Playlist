//
//  AVPlayerManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 1/6/25.
//

import AVKit

// This player manager is no longer used. But kept around in a compilable state.
public class AVPlayerManager {
    private let fileURL: URL
    private var audioPlayer: AVPlayer?
    
    init (fileURL: URL) {
        self.fileURL = fileURL
        self.audioPlayer = nil  // We create an audioPlayer instance only when required
    }
    
    @objc private func handleFinishedPlaying (notification: NSNotification) {
        NotificationCenter.default.post (name: .finishedPlaying, object: nil)   // notification name defined in AVAudioPlayerHandler
    }
    
    public static func createAVPlayer (fileURL: URL) -> AVPlayer? {
        let player = AVPlayer (url: fileURL)
        return player
    }
    
    public func play () {
        if self.audioPlayer == nil {
            guard let audioPlayer = AVPlayerManager.createAVPlayer (fileURL: fileURL) else {
                debugPrint ("Cannot create AVAudio Player")
                return
            }
            
            self.audioPlayer = audioPlayer
            NotificationCenter.default.addObserver (self, selector: #selector (handleFinishedPlaying), name: .AVPlayerItemDidPlayToEndTime, object: nil)
        }
        
        NotificationCenter.default.post (name: .avPlayer, object: nil)   // notification name defined in PlayerType
        self.audioPlayer?.automaticallyWaitsToMinimizeStalling = false
        self.audioPlayer?.playImmediately(atRate: 1.0)
    }
    
    public func playAt (atTime: Double) {
        let time = CMTime (seconds: atTime, preferredTimescale: 600)
        self.audioPlayer?.seek (to: time)
    }
    
    public func isPlaying () -> Bool {
        return self.audioPlayer?.timeControlStatus == .playing
    }
    
    public func pause () {
        self.audioPlayer?.pause ()
    }
    
    public func stop () {
        self.audioPlayer?.pause ()
            
        // On stopping,discard the audioPlayer. This ensures that audioplayer objects do not proliferate.
        // If the Playable is played again, then a new audioplayer object is created.
        self.audioPlayer = nil
        NotificationCenter.default.removeObserver (self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
    }
    
    public func getCurrentTime () -> TimeInterval {
        let cmTime = audioPlayer?.currentTime () ?? CMTime.zero
        let seconds = CMTimeGetSeconds (cmTime)  // Convert CMTime to second
        
        return seconds
    }
}
