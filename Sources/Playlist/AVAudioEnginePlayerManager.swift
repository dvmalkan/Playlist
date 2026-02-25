//
//  AVAudioEnginePlayerManager.swift
//  Playlist
//
//  Created as a high-fidelity alternative to AVAudioPlayerManager.
//

import AVFoundation
import MyUtilLib

enum AudioMode {
    case studio
    case room
    case live
    case midnight
}

private func apply (mode: AudioMode, reverbNode: AVAudioUnitReverb, eqNode: AVAudioUnitEQ) {
    switch mode {
    case .studio:
        reverbNode.loadFactoryPreset (.smallRoom)
        reverbNode.wetDryMix = 0
        
        eqNode.bands[0].gain = 0   // flat
        eqNode.bands[1].gain = 0
        eqNode.bands[2].gain = 0
    case .room:
        reverbNode.loadFactoryPreset (.smallRoom)
        reverbNode.wetDryMix = 12
        
        eqNode.bands[0].gain = 0
        eqNode.bands[1].gain = 0
        eqNode.bands[2].gain = 1.5     // slight air
    case .live:
        reverbNode.loadFactoryPreset (.mediumHall)
        reverbNode.wetDryMix = 18
        
        eqNode.bands[0].gain = 1.5     // subtle
        eqNode.bands[1].gain = 0
        eqNode.bands[2].gain = 2.0     // brightness
        
    case .midnight:
        reverbNode.loadFactoryPreset (.smallRoom)
        reverbNode.wetDryMix = 8
        
        eqNode.bands[0].gain = 1.0     // warmth
        eqNode.bands[1].gain = -1.0    // soften mids
        eqNode.bands[2].gain = -3.0     // soften harsh highs
    }
}

@available(iOS 15.0, *)
public class AVAudioEnginePlayerManager {
    private let fileURL: URL
    
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var eqNode: AVAudioUnitEQ?
    private var reverbNode: AVAudioUnitReverb?
    private var audioFile: AVAudioFile?
    
    private var currentFramePosition = AVAudioFramePosition (0.0)      // Set by pause () to determine from where to restart playing
    private var playAtFromFrame = AVAudioFramePosition (0.0)        // Set by playAt () to store from where playing started
    private var engineSampleRate: Double = 0.0
    private var isCountingFrames: Bool = false

    public init (fileURL: URL) {
        self.fileURL = fileURL
    }
    
    private func configureEQBands (eqNode: AVAudioUnitEQ) {
        let low = eqNode.bands[0]
        low.filterType = .lowShelf
        low.frequency = 100
        low.bandwidth = 0.5
        low.gain = 0
        low.bypass = false
        
        let mid = eqNode.bands[1]
        mid.filterType = .parametric
        mid.frequency = 1000
        mid.bandwidth = 1.0
        mid.gain = 0
        mid.bypass = false
        
        let high = eqNode.bands[2]
        high.filterType = .highShelf
        high.frequency = 8000
        high.bandwidth = 0.5
        high.gain = 0
        high.bypass = false
    }
    
    // Setup self.audioFile, if needed
    private func setupAudioFile () {
        guard audioFile == nil else { return }
        
        do {
            self.audioFile = try AVAudioFile (forReading: fileURL)
        } catch {
            AppLog.error ("Failed to read audio file: \(error)")
            self.audioFile = nil
            return
        }
        
    }
    
    private func installTrackingTap () {
        guard let engine else { return }
        
        let mixerNode = engine.mainMixerNode
        let format = mixerNode.outputFormat (forBus: 0)
        
        // The tap code does not run on the main thread. Instead on "Audio render thread". So need to be careful to not access
        // the playerNode which could at the same time be accessed on the main thread. So access only local 'self' variables.
        mixerNode.installTap (onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, time in
            guard let self = self else { return }
            guard self.isCountingFrames else { return }

            // Count rendered frames
            let frameLength = AVAudioFramePosition (buffer.frameLength)
            self.currentFramePosition += frameLength
        }
    }
    
    // Setup the engine, playerNode, eqNode and reverbNode if needed.
    // Return True if new Engine setup, False if not
    private func setupEngine () -> Bool {
        guard engine == nil, playerNode == nil, eqNode == nil, reverbNode == nil else { return false }
        
        // Create and attach audio engine components
        let newEngine = AVAudioEngine ()
        let newPlayerNode = AVAudioPlayerNode ()
        
        let newEQNode = AVAudioUnitEQ (numberOfBands: 3)
        configureEQBands (eqNode: newEQNode)
        
        let newReverbNode = AVAudioUnitReverb ()
        newReverbNode.loadFactoryPreset (.smallRoom)
        newReverbNode.wetDryMix = 0
        
        newEngine.attach (newPlayerNode)
        newEngine.attach (newEQNode)
        newEngine.attach (newReverbNode)

        /*
        // Dry path
        newEngine.connect (newPlayerNode, to: newEngine.mainMixerNode, format: nil)
        
        // Wet path
        newEngine.connect (newPlayerNode, to: newReverbMixerNode, format: nil)
        newEngine.connect (newReverbMixerNode, to: newReverbNode, format: nil)
        newEngine.connect (newReverbNode, to: newEngine.mainMixerNode, format: nil)
        newReverbNode.wetDryMix = 100
        newReverbNode.loadFactoryPreset (.largeRoom)
         */

        newEngine.connect (newPlayerNode, to: newEQNode, format: nil)
        newEngine.connect (newEQNode, to: newReverbNode, format: nil)
        newEngine.connect (newReverbNode, to: newEngine.mainMixerNode, format: nil)
        
        newEngine.prepare ()

        self.engineSampleRate = newEngine.outputNode.outputFormat (forBus: 0).sampleRate
        
        apply (mode: .room, reverbNode: newReverbNode, eqNode: newEQNode)
        
        engine = newEngine
        playerNode = newPlayerNode
        eqNode = newEQNode
        reverbNode = newReverbNode
        
        installTrackingTap ()
        
        return true
    }
    
    private func completionHandler () {
        guard let playerNode else { return }
        guard let audioFile else { return }
        
        let fileLength = audioFile.length
        if currentFramePosition >= fileLength - 1 {
            AppLog.info ("✅ Natural completion")
            // self.stop ()
            
            // Notification declared in AVAudioPlayerHandler
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
            
        } else {
            print ("currentFramePosition = \(currentFramePosition), fileLength = \(fileLength)")
            AppLog.info ("⚠️ Interrupted or stopped early")
        }
    }
    
    public func play () {
        guard let playerNode else { return }
        if playerNode.isPlaying {
            return
        }
        
        playAt (atFrame: currentFramePosition)
    }
    
    // PlayAt from given frame position
    private func playAt (atFrame: AVAudioFramePosition) {
        let newEngineSetup = setupEngine ()
        
        guard let engine = engine, let playerNode = playerNode else { return }
        
        if !engine.isRunning {
            try? engine.start ()
        }
        
        guard let audioFile else { return }
        
        var startingFrame = atFrame
        var remainingFrames = audioFile.length - startingFrame
        
        // In the edge case of remainingFrames = 0, scheduleSegment crashes.
        if remainingFrames <= 0 {
            remainingFrames = 1
            startingFrame = audioFile.length - 1
        }

        if !newEngineSetup {        // If a new engine was setup, then we do not need to stop/reset the playerNode.
            playerNode.stop ()
            playerNode.reset ()
        }
        
        playerNode.scheduleSegment (audioFile, startingFrame: startingFrame, frameCount: AVAudioFrameCount (remainingFrames), at: nil, completionCallbackType: .dataPlayedBack) { _ in
            DispatchQueue.main.async {
                self.completionHandler ()
            }
        }
        
        playerNode.play ()
        NotificationCenter.default.post (name: .avAudioEnginePlayer, object: nil)   // notification name defined in PlayerType
        
        self.playAtFromFrame = startingFrame
        self.currentFramePosition = startingFrame
        self.isCountingFrames = true
    }
    
    // PlayAt from atTime in seconds
    public func playAt (atTime: Double) {
        setupAudioFile ()
        
        guard let audioFile else { return }
        let fileSampleRate = audioFile.processingFormat.sampleRate
        let playAtFramePosition = AVAudioFramePosition (atTime * fileSampleRate)
        
        playAt (atFrame: playAtFramePosition)
    }
    
    public func isPlaying () -> Bool {
        return playerNode?.isPlaying ?? false
    }
    
    public func pause () {
        guard let playerNode else { return }
        playerNode.pause ()
        self.isCountingFrames = false
    }
    
    public func stop () {
        guard let engine = engine, let playerNode = playerNode else { return }
        
        // Stop playback
        playerNode.stop ()
        
        // Detach and nil out audio engine components
        if let eqNode {
            engine.detach (eqNode)
        }
        self.eqNode = nil

        if let reverbNode {
            engine.detach (reverbNode)
        }
        self.reverbNode = nil

        engine.detach (playerNode)
        self.playerNode = nil
        
        // Stop and nil engine
        engine.stop ()
        self.engine = nil
    }

    public func getCurrentTime  () -> TimeInterval {
        let currentTime = Double (currentFramePosition) / engineSampleRate
        return currentTime > 0.0 ? currentTime : 0.0
    }
}
