//
//  AVAudioFileManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/21/26.
//

import AVFoundation
import MyUtilLib

// AVAudioFileManager works in conjuction with an instance of an AVAudioEngineManager.
// Each AVAudioFileManager instance manages one AVAudioFile instance.
// One AVAudioFileManager instance is associated with one PlayableItem that uses the engine to play audio.
enum PrepareStatus {
    case Success
    case AudioFileFailure
    case AudioEngineFailure
}

@available(macOS 12.0, *)
@available(iOS 15.0, *)
class AVAudioFileManager {
    private let fileURL: URL
    
    private var audioFile: AVAudioFile?

    init (fileURL: URL) {
        self.fileURL = fileURL
    }
    
    // prepare self.audioFile, if needed
    // return true if audioFile is already set, or successfully setup. Else return false
    private func prepareAudioFile () -> Bool {
        guard audioFile == nil else { return true }
        
        do {
            self.audioFile = try AVAudioFile (forReading: fileURL)
            return true
        } catch {
            AppLog.error ("AvAudioFileManager: Failed to read audio file: \(error)")
            self.audioFile = nil
            return false
        }
    }
    
    func prepareToPlay (audioEngineManager: AVAudioEngineManager) -> PrepareStatus {
        // We do a 2-step preparation.
        // In the first step, if the audioFile cannot be prepared, then it means
        // we are dealing with a DRM item. In which case a higher level caller needs to switch
        // the Playable's PlayableItem to MediaControllerPlayableItem.
        if prepareAudioFile () == false {
            return .AudioFileFailure
        }
        guard let audioFile else { return .AudioFileFailure }
        
        // In the second step, if engineManager cannot be prepareed, then switch to MPMusicPlayerManager.
        // Typically, the engineManager cannot be prepared when the app is in the background state and the player
        // switches from a MediaControllerPlayableItem to on that uses the AVAudioFileManager. In the background
        // mode, the preparation of the engineManager can fail.
        if audioEngineManager.prepareToPlay (audioFile: audioFile) == false {
            /*
            let player = AVPlayer (url: fileURL)
            player.play ()
             */
            return .AudioEngineFailure
        }
        
        return .Success
    }

    public func play (audioEngineManager: AVAudioEngineManager, userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        guard let audioFile else { return }
        audioEngineManager.play (userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    // PlayAt from atTime in seconds
    public func playAt (audioEngineManager: AVAudioEngineManager, atTime: Double, userInitiated: Bool = true, audioSettings: AudioSettings? = nil) {
        guard let audioFile else { return }
        audioEngineManager.playAt (atTime: atTime, userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    public func isPlaying (audioEngineManager: AVAudioEngineManager) -> Bool {
        guard let audioFile else { return false }
        return audioEngineManager.isPlaying (audioFile: audioFile)
    }
    
    public func pause (audioEngineManager: AVAudioEngineManager, userInitiated: Bool) {
        guard let audioFile else { return }
        audioEngineManager.pause (userInitiated: userInitiated)
    }
    
    public func stop (audioEngineManager: AVAudioEngineManager) {
        guard let audioFile else { return }
        audioEngineManager.stop ()
        self.audioFile = nil
    }

    public func getCurrentTime  (audioEngineManager: AVAudioEngineManager) -> TimeInterval {
        guard let audioFile else { return 0 }
        return audioEngineManager.getCurrentTime ()
    }
    
} // AVAudioFileManager
