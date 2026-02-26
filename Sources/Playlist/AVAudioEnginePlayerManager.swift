//
//  AVAudioEnginePlayerManager.swift
//  Playlist
//
//  Created as a high-fidelity alternative to AVAudioPlayerManager.
//

import AVFoundation
import MyUtilLib


private func applyAudioMode5 (mode: AudioMode, reverbUnit: AVAudioUnitReverb, delayUnit: AVAudioUnitDelay, eqUnit: AVAudioUnitEQ) {
    print("Applying mode: \(mode)")
    switch mode {
    case .Studio:
        reverbUnit.loadFactoryPreset (.mediumRoom)
        reverbUnit.wetDryMix = 0

        delayUnit.wetDryMix = 0

        eqUnit.bands[0].gain = 0.0   // Low shelf
        eqUnit.bands[1].gain = 0.0   // Low-mid
        eqUnit.bands[2].gain = 0.0   // Mid
        eqUnit.bands[3].gain = 0.0   // High-mid
        eqUnit.bands[4].gain = 0.0   // High shelf

    case .Room:
        reverbUnit.loadFactoryPreset(.mediumRoom)
        reverbUnit.wetDryMix = 16

        // For subtle ambience
        delayUnit.wetDryMix = 8
        delayUnit.delayTime = 0.18

        eqUnit.bands[0].gain = 1.0   // Low shelf: gentle warmth
        eqUnit.bands[1].gain = 0.0   // Low-mid: neutral
        eqUnit.bands[2].gain = 0.0   // Mid: neutral
        eqUnit.bands[3].gain = 0.0   // High-mid: neutral
        eqUnit.bands[4].gain = 1.0   // High shelf: slight brightness

    case .Live:
        reverbUnit.loadFactoryPreset(.largeHall)
        reverbUnit.wetDryMix = 30

        delayUnit.wetDryMix = 15
        delayUnit.delayTime = 0.22

        eqUnit.bands[0].gain = 3.0   // Low shelf: punch bass
        eqUnit.bands[1].gain = -1.0  // Low-mid: reduce mud
        eqUnit.bands[2].gain = 1.0   // Mid: presence
        eqUnit.bands[3].gain = 1.5   // High-mid: clarity
        eqUnit.bands[4].gain = 2.0   // High shelf: air/brightness

    case .Midnight:
        reverbUnit.loadFactoryPreset(.smallRoom)
        reverbUnit.wetDryMix = 15

        delayUnit.wetDryMix = 0

        eqUnit.bands[0].gain = 2.0   // Low shelf: warmth
        eqUnit.bands[1].gain = -1.0  // Low-mid: optional softening
        eqUnit.bands[2].gain = -2.0  // Mid: soften presence
        eqUnit.bands[3].gain = -3.0  // High-mid: reduce harshness
        eqUnit.bands[4].gain = -3.0  // High shelf: soften highs
        
        /*
    case .Car:
        // Compensate for road noise & cabin acoustics
        reverbUnit.loadFactoryPreset (.smallRoom)
        reverbUnit.wetDryMix = 8
        
        delayUnit.delayTime = 0.01
        delayUnit.wetDryMix = 5
        delayUnit.feedback = 0

        eqUnit.bands[0].gain = 2.0   // Low shelf: warmth
        eqUnit.bands[1].gain = -2.0  // Low-mid: Remove car mud
        eqUnit.bands[2].gain = 1.5   // Mid: for Vocal clarity
        eqUnit.bands[3].gain = 2.0   // High-mid: Presence for speech/music
        eqUnit.bands[4].gain = 1.0   // High shelf: light sparkle
         */
    case .Car:
        // Reverb - minimal
        reverbUnit.loadFactoryPreset(.smallRoom)
        reverbUnit.wetDryMix = 5

        // Delay - off
        delayUnit.wetDryMix = 0
        delayUnit.feedback = 0

        // EQ - balanced for car cabin
        eqUnit.bands[0].gain = 1.5   // Low shelf: Bass control
        eqUnit.bands[1].gain = -2.0  // Low-mid: Reduce mud
        eqUnit.bands[2].gain = 1.0   // Mid: Vocal clarity
        eqUnit.bands[3].gain = 1.5   // High-mid: Presence
        eqUnit.bands[4].gain = 1.0   // High shelf: Air
    }
}
/*
private func applyAudioMode3 (mode: AudioMode, reverbUnit: AVAudioUnitReverb, delayUnit: AVAudioUnitDelay, eqUnit: AVAudioUnitEQ) {
    print ("Applying mode: \(mode)")
    switch mode {
    case .Studio:   // Neutral, minimal spatial coloring
        reverbUnit.loadFactoryPreset (.mediumRoom)
        reverbUnit.wetDryMix = 0
        
        delayUnit.wetDryMix = 0
        
        eqUnit.bands[0].gain = 0   // flat
        eqUnit.bands[1].gain = 0
        eqUnit.bands[2].gain = 0
    case .Room:     // Speaker simulation feel
        reverbUnit.loadFactoryPreset (.mediumRoom)
        reverbUnit.wetDryMix = 25
        
        delayUnit.wetDryMix = 10
        delayUnit.delayTime = 0.01
        
        eqUnit.bands[0].gain = 1.0  // Gentle warmth
        eqUnit.bands[1].gain = 0.0  // Neutral
        eqUnit.bands[2].gain = 1.0  // Slight brightness
    case .Live:     // Wider deeper immersive
        reverbUnit.loadFactoryPreset (.largeHall)
        reverbUnit.wetDryMix = 40   // Clear ambience
        
        delayUnit.wetDryMix = 20
        delayUnit.wetDryMix = 0.02
        
        eqUnit.bands[0].gain = 3.0  // Punch bass
        eqUnit.bands[1].gain = 1.5  // Presence
        eqUnit.bands[2].gain = 4.0  // Air/Clarity
        
    case .Midnight:     // Reduced dynamics, narrow
        reverbUnit.loadFactoryPreset (.smallRoom)
        reverbUnit.wetDryMix = 15   // Gentle ambience
        
        delayUnit.wetDryMix = 0
        
        eqUnit.bands[0].gain = 2.0     // warmth
        eqUnit.bands[1].gain = -2.0    // soften mids
        eqUnit.bands[2].gain = -4.0     // soften harsh highs
    }
}
 */


private func configureEQBands5 (eqUnit: AVAudioUnitEQ) {
    // Expect eqUnit to be created with numberOfBands: 5
    let low = eqUnit.bands[0]
    low.filterType = .lowShelf
    low.frequency = 60      // To control deep bass
    low.bandwidth = 0.5
    low.gain = 0
    low.bypass = false

    let lowMid = eqUnit.bands[1]
    lowMid.filterType = .parametric
    lowMid.frequency = 250      // Classic mud-control zone
    lowMid.bandwidth = 1.0
    lowMid.gain = 0
    lowMid.bypass = false

    let mid = eqUnit.bands[2]
    mid.filterType = .parametric
    mid.frequency = 1000
    mid.bandwidth = 1.0
    mid.gain = 0
    mid.bypass = false

    let highMid = eqUnit.bands[3]
    highMid.filterType = .parametric
    highMid.frequency = 4000        // Standard presence boost zone
    highMid.bandwidth = 1.0
    highMid.gain = 0
    highMid.bypass = false

    let high = eqUnit.bands[4]
    high.filterType = .highShelf
    high.frequency = 10000
    high.bandwidth = 0.5
    high.gain = 0
    high.bypass = false
}
/*
private func configureEQBands3 (eqUnit: AVAudioUnitEQ) {
    let low = eqUnit.bands[0]
    low.filterType = .lowShelf
    low.frequency = 100
    low.bandwidth = 0.5
    low.gain = 0
    low.bypass = false
    
    let mid = eqUnit.bands[1]
    mid.filterType = .parametric
    mid.frequency = 1000
    mid.bandwidth = 1.0
    mid.gain = 0
    mid.bypass = false
    
    let high = eqUnit.bands[2]
    high.filterType = .highShelf
    high.frequency = 8000
    high.bandwidth = 0.5
    high.gain = 0
    high.bypass = false
}
 */

@available(iOS 15.0, *)
public class AVAudioEnginePlayerManager {
    private let fileURL: URL
    
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var eqUnit: AVAudioUnitEQ?
    private var reverbUnit: AVAudioUnitReverb?
    private var delayUnit: AVAudioUnitDelay?
    
    private var audioFile: AVAudioFile?
    private var playSettings: PlaySettings
    
    private var currentFramePosition = AVAudioFramePosition (0.0)      // Set by pause () to determine from where to restart playing
    private var playAtFromFrame = AVAudioFramePosition (0.0)        // Set by playAt () to store from where playing started
    private var engineSampleRate: Double = 0.0
    private var isCountingFrames: Bool = false

    public init (fileURL: URL) {
        self.fileURL = fileURL
        self.playSettings = PlaySettings (audioMode: .Studio)
    }
    
    deinit {
        NotificationCenter.default.removeObserver (self, name: .audioModeChange, object: nil)
    }
    
    @objc func audioModeChange (notification: NSNotification) {
        // Expect userInfo to contain key "audioMode" with an AudioMode value
        guard let mode = notification.object as? AudioMode else {
            print("audioModeChange: missing or invalid audioMode in userInfo")
            return
        }
        // Update local play settings
        self.playSettings.audioMode = mode
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit else {
            print("audioModeChange: audio units not ready; will apply on next engine setup")
            return
        }
        
        applyAudioMode5 (mode: mode, reverbUnit: reverbUnit, delayUnit: delayUnit, eqUnit: eqUnit)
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
    
    private func logAudioUnit (audioUnit: AVAudioUnit) {
        if let tree = audioUnit.auAudioUnit.parameterTree {
            for param in tree.allParameters {
                print("""
                Identifier: \(param.identifier)
                Name: \(param.displayName)
                Value: \(param.value)
                Min: \(param.minValue)
                Max: \(param.maxValue)
                Unit: \(param.unit)
                """)
            }
        }
    }
    
    // Setup the engine, playerNode, eqUnit and reverbUnit if needed.
    // Return True if new Engine setup, False if not
    private func setupEngine () -> Bool {
        guard engine == nil, playerNode == nil else { return false }
        
        // Create and attach audio engine components
        let newEngine = AVAudioEngine ()
        let newPlayerNode = AVAudioPlayerNode ()
        
        let newEQUnit = AVAudioUnitEQ (numberOfBands: 5)
        configureEQBands5 (eqUnit: newEQUnit)
        
        let newReverbUnit = AVAudioUnitReverb ()
        logAudioUnit (audioUnit: newReverbUnit)

        // some defaults for reverb Unit
        newReverbUnit.loadFactoryPreset (.mediumRoom)
        newReverbUnit.wetDryMix = 0
        
        let newDelayUnit = AVAudioUnitDelay ()
        
        // Some defaults for delay Unit
        newDelayUnit.delayTime = 0.02       // 200 ms
        newDelayUnit.wetDryMix = 15         // mostly dry
        newDelayUnit.feedback = 10          // minimal echo

        newEngine.attach (newPlayerNode)
        newEngine.attach (newEQUnit)
        newEngine.attach (newReverbUnit)
        newEngine.attach (newDelayUnit)

        NotificationCenter.default.addObserver (self, selector: #selector(self.audioModeChange(notification:)), name: .audioModeChange, object: nil)
        
        /*
        // Dry path
        newEngine.connect (newPlayerNode, to: newEngine.mainMixerNode, format: nil)
        
        // Wet path
        newEngine.connect (newPlayerNode, to: newReverbMixerNode, format: nil)
        newEngine.connect (newReverbMixerNode, to: newReverbUnit, format: nil)
        newEngine.connect (newReverbUnit, to: newEngine.mainMixerNode, format: nil)
        newReverbUnit.wetDryMix = 100
        newReverbUnit.loadFactoryPreset (.largeRoom)
         */

        // First provide the raw music to the EQ unit, to shape the raw signal
        newEngine.connect (newPlayerNode, to: newEQUnit, format: nil)
        
        // Delay before reverb
        newEngine.connect (newEQUnit, to: newDelayUnit, format: nil)
        newEngine.connect (newDelayUnit, to: newReverbUnit, format: nil)
        
        newEngine.connect (newReverbUnit, to: newEngine.mainMixerNode, format: nil)

        newEngine.prepare ()

        self.engineSampleRate = newEngine.outputNode.outputFormat (forBus: 0).sampleRate
        
        applyAudioMode5 (mode: playSettings.audioMode, reverbUnit: newReverbUnit, delayUnit: newDelayUnit, eqUnit: newEQUnit)
        
        engine = newEngine
        playerNode = newPlayerNode
        eqUnit = newEQUnit
        reverbUnit = newReverbUnit
        delayUnit = newDelayUnit
        
        installTrackingTap ()
        
        return true
    }
    
    private func completionHandler () {
        guard let playerNode else { return }
        guard let audioFile else { return }
        
        let sampleRate = audioFile.processingFormat.sampleRate
        let framesFor20ms = AVAudioFramePosition (sampleRate * 0.02)
        let tolerance = max (2048, framesFor20ms)
        
        let fileLength = audioFile.length
        if currentFramePosition >= fileLength - tolerance {
            AppLog.info ("✅ Natural completion")
            self.stop ()
            
            // Notification declared in AVAudioPlayerHandler
            NotificationCenter.default.post (name: .finishedPlaying, object: nil)
            
        } else {
            print ("currentFramePosition = \(currentFramePosition), fileLength = \(fileLength)")
            AppLog.info ("⚠️ Interrupted or stopped early")
        }
    }
    
    public func play(playSettings: PlaySettings? = nil) {
        guard let playerNode else { return }
        if playerNode.isPlaying {
            return
        }
        // Ensure audio file is ready
        setupAudioFile()
        
        playAt(atFrame: currentFramePosition, playSettings: playSettings)
    }
    
    // PlayAt from given frame position
    private func playAt (atFrame: AVAudioFramePosition, playSettings: PlaySettings? = nil) {
        if let playSettings {
            self.playSettings = playSettings
        }
        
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
    public func playAt (atTime: Double, playSettings: PlaySettings? = nil) {
        setupAudioFile ()
        
        guard let audioFile else { return }
        let fileSampleRate = audioFile.processingFormat.sampleRate
        let playAtFramePosition = AVAudioFramePosition (atTime * fileSampleRate)
        
        playAt (atFrame: playAtFramePosition, playSettings: playSettings)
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
        if let eqUnit {
            engine.detach (eqUnit)
        }
        self.eqUnit = nil

        if let reverbUnit {
            engine.detach (reverbUnit)
        }
        self.reverbUnit = nil
        
        if let delayUnit {
            engine.detach (delayUnit)
        }
        self.delayUnit = nil

        engine.detach (playerNode)
        self.playerNode = nil
        
        // Stop and nil engine
        engine.stop ()
        self.engine = nil
        
        NotificationCenter.default.removeObserver (self, name: .audioModeChange, object: nil)
    }

    public func getCurrentTime  () -> TimeInterval {
        let currentTime = Double (currentFramePosition) / engineSampleRate
        return currentTime > 0.0 ? currentTime : 0.0
    }
}

