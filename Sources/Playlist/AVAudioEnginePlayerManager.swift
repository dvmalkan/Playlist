//
//  AVAudioEnginePlayerManager.swift
//  Playlist
//
//  Created as a high-fidelity alternative to AVAudioPlayerManager.
//

import AVFoundation
import UIKit
import MyUtilLib

@available(iOS 15.0, *)
private func initializeEQUnit (frequencies: [Float], to eqUnit: AVAudioUnitEQ) {
    guard frequencies.count == eqUnit.bands.count else { return }
    
    AppLog.info ("applying frequencies: \(frequencies)")

    for i in 0..<eqUnit.bands.count {

        let band = eqUnit.bands[i]

        if i == 0 {
            band.filterType = .lowShelf
        } else if i == eqUnit.bands.count - 1 {
            band.filterType = .highShelf
        } else {
            band.filterType = .parametric
        }

        band.frequency = frequencies[i]
        band.bandwidth = 1.0
        band.bypass = false

       band.gain = 0
    }
}

@available(iOS 15.0, *)
private func applyAudioModeAndOuput (audioMode: AudioMode, audioOutput: AudioOutput, reverbUnit: AVAudioUnitReverb, delayUnit: AVAudioUnitDelay, eqUnit: AVAudioUnitEQ) {
    
    AppLog.info ("Applying mode: \(audioMode) for output: \(audioOutput)")
    
    // Audio Mode EQ Gains
    let eqGains = audioMode.getEQGains ()
    // Audio utput EQ Offsets
    let eqOffsets = audioOutput.getEQGainOffsets ()
    
    // ---- Final EQ (Additive) ----
    for i in 0...4 {
        eqUnit.bands[i].gain = eqGains[i] + eqOffsets[i]
    }
    
    var (reverbPreset, reverbWetDryMix) = audioMode.getReverbUnitFactors ()
    var (delayWetDryMix, delayTime) = audioMode.getDelayUnitFactors ()
    
    // ---- Reverb Scaling (gentle) ----
    let reverbScale = audioOutput.getReverbUnitScale ()
    let delayScale = audioOutput.getDelayUnitScale ()
    
    reverbUnit.wetDryMix = reverbWetDryMix * reverbScale
    delayUnit.wetDryMix = delayWetDryMix * delayScale
}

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
        self.playSettings = PlaySettings (audioMode: .Original, audioOutput: .BuiltInSpeaker)
    }
    
    deinit {
        NotificationCenter.default.removeObserver (self, name: .audioModeChange, object: nil)
        NotificationCenter.default.removeObserver (self, name: .audioOutputChange, object: nil)
    }
    
    @objc func audioModeChange (notification: NSNotification) {
        // Expect notification.object to be an AudioMode value
        guard let audioMode = notification.object as? AudioMode else {
            AppLog.error ("audioModeChange: missing or invalid audioMode in userInfo")
            return
        }
        // Update local play settings
        self.playSettings.audioMode = audioMode
        
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit else {
            AppLog.error ("audioModeChange: audio units not available to update")
            return
        }
        
        let audioOutput = self.playSettings.audioOutput
        applyAudioModeAndOuput (audioMode: audioMode, audioOutput: audioOutput, reverbUnit: reverbUnit, delayUnit: delayUnit, eqUnit: eqUnit)
    }
    
    @objc func audioOutputChange (notification: NSNotification) {
        // Expect notification.object to be an AudioOutput value
        guard let audioOutput = notification.object as? AudioOutput else {
            AppLog.error ("audioOutputChange: missing or invalid audioOutput in userInfo")
            return
        }
        // Update local play settings
        self.playSettings.audioOutput = audioOutput
        
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit else {
            AppLog.error ("audioOutputChange: audio units not available to update")
            return
        }
        
        // Apply output-specific EQ profile before mode adjustments
        let frequencies = audioOutput.getEQFrequencies ()
        initializeEQUnit (frequencies: frequencies, to: eqUnit)
        
        let audioMode = self.playSettings.audioMode
        applyAudioModeAndOuput (audioMode: audioMode, audioOutput: audioOutput, reverbUnit: reverbUnit, delayUnit: delayUnit, eqUnit: eqUnit)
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
        // configureEQBands (eqUnit: newEQUnit)
        
        let audioOutput = playSettings.audioOutput
        let frequencies = audioOutput.getEQFrequencies ()
        initializeEQUnit (frequencies: frequencies, to: newEQUnit)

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
        NotificationCenter.default.addObserver (self, selector: #selector(self.audioOutputChange(notification:)), name: .audioOutputChange, object: nil)

        // First provide the raw music to the EQ unit, to shape the raw signal
        newEngine.connect (newPlayerNode, to: newEQUnit, format: nil)
        
        // Delay before reverb
        newEngine.connect (newEQUnit, to: newDelayUnit, format: nil)
        newEngine.connect (newDelayUnit, to: newReverbUnit, format: nil)
        
        newEngine.connect (newReverbUnit, to: newEngine.mainMixerNode, format: nil)

        newEngine.prepare ()

        self.engineSampleRate = newEngine.outputNode.outputFormat (forBus: 0).sampleRate
        
        applyAudioModeAndOuput (audioMode: playSettings.audioMode, audioOutput: audioOutput, reverbUnit: newReverbUnit, delayUnit: newDelayUnit, eqUnit: newEQUnit)
        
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
    
    public func play (playSettings: PlaySettings? = nil) {
        guard let playerNode else { return }
        if playerNode.isPlaying {
            return
        }
        // Ensure audio file is ready
        setupAudioFile()
        
        playAt (atFrame: currentFramePosition, playSettings: playSettings)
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
        NotificationCenter.default.removeObserver (self, name: .audioOutputChange, object: nil)
    }

    public func getCurrentTime  () -> TimeInterval {
        let currentTime = Double (currentFramePosition) / engineSampleRate
        return currentTime > 0.0 ? currentTime : 0.0
    }
}

