//
//  AVAudioFileManager.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/21/26.
//

#if os(iOS)

import AVFoundation
import MyUtilLib

@available(iOS 16.0, *)
// AVAudioFileManager works in conjuction with an instance of an AVAudioEngineManager.
// Each AVAudioFileManager instance manages one AVAudioFile instance.
// One AVAudioFileManager instance is associated with one PlayableItem that uses the engine to play audio.
class AVAudioFileManager : AVFileURLAudio {
    private let fileURL: URL
    private var audioFile: AVAudioFile?

    init (fileURL: URL) {
        self.fileURL = fileURL
    }
    
    // prepare self.audioFile, if needed
    // return true if audioFile is already set, or successfully setup. Else return false
    private func prepareAudioFile () throws {
        guard audioFile == nil else { return }
        
        do {
            self.audioFile = try AVAudioFile (forReading: fileURL)
        } catch {
            AppLog.error ("AvAudioFileManager: Failed to read audio file: \(error)")
            self.audioFile = nil
            throw ErrorAVAudioFilePrepare.AudioFileFailure ("Cannot prepare audio file. Possible DRM issue")
        }
    }
    
    func prepareToPlay (playContext: PlayContext) throws {
        // We do a 2-step preparation.
        // In the first step, if the audioFile cannot be prepared, then it means
        // we are dealing with a DRM item. In which case a higher level caller needs to switch
        // the Playable's PlayableItem to MediaControllerPlayableItem.
        try prepareAudioFile ()
        guard let audioFile else {
            throw ErrorAVAudioFilePrepare.AudioFileFailure ("Cannot prepare audio file. Possible DRM issue")
        }
        
        // In the second step, if engineManager cannot be prepareed, then switch to MPMusicPlayerManager.
        // Typically, the engineManager cannot be prepared when the app is in the background state and the player
        // switches from a MediaControllerPlayableItem to on that uses the AVAudioFileManager. In the background
        // mode, the preparation of the engineManager can fail.
        let audioEngineManager = playContext.audioEngineManager
        try audioEngineManager.prepareToPlay (audioFile: audioFile)
    }

    public func play (playContext: PlayContext, audioSettings: AudioSettings? = nil) {
        let audioEngineManager = playContext.audioEngineManager
        audioEngineManager.play (audioSettings: audioSettings)
    }
    
    // PlayAt from atTime in seconds
    public func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings? = nil) {
        let audioEngineManager = playContext.audioEngineManager
        audioEngineManager.playAt (atTime: atTime, audioSettings: audioSettings)
    }
    
    public func isPlaying (playContext: PlayContext) -> Bool {
        guard let audioFile else { return false }
        let audioEngineManager = playContext.audioEngineManager
        return audioEngineManager.isPlaying (audioFile: audioFile)
    }
    
    public func pause (playContext: PlayContext, userInitiated: Bool) {
        let audioEngineManager = playContext.audioEngineManager
        audioEngineManager.pause (userInitiated: userInitiated)
    }
    
    public func stop (playContext: PlayContext) {
        let audioEngineManager = playContext.audioEngineManager
        audioEngineManager.stop ()
        self.audioFile = nil
    }

    public func getCurrentTime  (playContext: PlayContext) -> TimeInterval {
        let audioEngineManager = playContext.audioEngineManager
        if audioFile == nil {
            return 0
        }
        let currentTime = audioEngineManager.getCurrentTime ()
        return currentTime
    }
    
} // AVAudioFileManager

#endif
