//
//  AVAudioEnginePlayerManager.swift
//  Playlist
//
//  Created as a high-fidelity alternative to AVAudioPlayerManager.
//

import AVFoundation
import MyUtilLib

@available(macOS 12.0, *)
@available(iOS 15.0, *)
public class AVAudioEnginePlayerManager {
    private let fileURL: URL
    
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var eqUnit: AVAudioUnitEQ?
    private var reverbUnit: AVAudioUnitReverb?
    private var delayUnit: AVAudioUnitDelay?
    private var virtualBassUnit: AVAudioUnit?

    private var audioFile: AVAudioFile?
    private var audioSettings: AudioSettings
    
    private var currentFramePosition = AVAudioFramePosition (0.0)
    
    private var engineSampleRate: Double = 0.0
    
    private var didRegisterObservers = false
    private var trackingTapInstalled = false
    
    // Monotonically increasing generation token for scheduled playback.
    // Any call that cancels the current schedule (stop/reset) must increment this token
    // to invalidate completions from the prior generation. A completion is only honored
    // if the token captured at schedule time matches the current token.
    private var scheduleStopToken: Int = 0

    // Expectation for a natural end of the currently scheduled segment.
    // - Set to true immediately before scheduleSegment (same generation as the captured token).
    // - Set to false whenever we cancel the schedule (stop/reset) or handle a non-user pause
    //   that we will not resume.
    // All reads/writes occur on the main queue, and completion classification first validates
    // the captured token against `scheduleStopToken` before consulting this flag.
    private var isScheduledCompletionExpected = true
    
    public init (fileURL: URL) {
        self.fileURL = fileURL
        self.audioSettings = AudioSettings (audioLocation: .Default, speakerType: .BuiltInSpeaker, eqBoosts: EQBoosts ())
    }
    
    deinit {
        if didRegisterObservers {
            NotificationCenter.default.removeObserver (self, name: .audioLocationChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .speakerTypeChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .eqBoostsChange, object: nil)
        }
    }
    
    private func applyAudioSettings (audioSettings: AudioSettings) {
        
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit else {
            AppLog.error ("applyAudioSettings: audio units not available to update")
            return
        }
        
        let audioLocation = audioSettings.audioLocation
        let speakerType = audioSettings.speakerType
        let eqBoosts = audioSettings.eqBoosts

        var eqGains = EQGains ()
        eqGains.compute (speakerType: speakerType, audioLocation: audioLocation, eqBoosts: eqBoosts)
        
        eqUnit.bands[0].gain = eqGains.subBass
        eqUnit.bands[1].gain = eqGains.bass
        eqUnit.bands[2].gain = eqGains.lowMid
        eqUnit.bands[3].gain = eqGains.mid
        eqUnit.bands[4].gain = eqGains.air
        eqUnit.bands[5].gain = eqGains.presence
        eqUnit.bands[6].gain = eqGains.brilliance
        eqUnit.bands[7].gain = eqGains.air

        let (reverbPreset, reverbWetDryMix) = audioLocation.getReverbUnitFactors ()
        let (delayWetDryMix, delayTime) = audioLocation.getDelayUnitFactors ()

        // ---- Speaker scaling ----
        let reverbScale = speakerType.getReverbUnitScale ()
        let delayScale = speakerType.getDelayUnitScale ()

        // ---- Final values ----
        let finalReverbMix = reverbWetDryMix * reverbScale
        let finalDelayMix = delayWetDryMix * delayScale

        // Recommended practical limits:
        // Effect    Recommended Max
        // Reverb wet/dry    40
        // Delay wet/dry    35
        // Delay time    0.03 – 0.20 s
        // Above these values: sound becomes echoey, clarity drops, music loses punch
        
        // ---- Apply reverb ----
        reverbUnit.loadFactoryPreset (reverbPreset)
        reverbUnit.wetDryMix = min (40, max (0, finalReverbMix))

        // ---- Apply delay ----
        delayUnit.wetDryMix = min (35, max (0, finalDelayMix))

        if let delayTime = delayTime {
            let clampedDelayTime = min(0.20, max(0.03, delayTime))
            delayUnit.delayTime = TimeInterval(clampedDelayTime)
        }
        
        let auVirtualBassUnit = virtualBassUnit?.auAudioUnit as? VirtualBassAudioUnit
        if let auVirtualBassUnit {
            auVirtualBassUnit.isActive = speakerType == .PhoneSpeaker || speakerType == .BuiltInSpeaker
        }
    }

    @objc func audioLocationChange (notification: NSNotification) {
        // Expect notification.object to be an AudioLocation value
        guard let audioLocation = notification.object as? AudioLocation else {
            AppLog.error ("audioLocationChange: missing or invalid audioLocation in userInfo")
            return
        }
        // Update local play settings
        self.audioSettings.audioLocation = audioLocation
        applyAudioSettings (audioSettings: self.audioSettings)
    }
    
    @objc func speakerTypeChange (notification: NSNotification) {
        // Expect notification.object to be an speakerType value
        guard let speakerType = notification.object as? SpeakerType else {
            AppLog.error ("speakerTypeChange: missing or invalid speakerType in userInfo")
            return
        }
        // Update local play settings
        self.audioSettings.speakerType = speakerType
        applyAudioSettings (audioSettings: self.audioSettings)
    }
    
    @objc func eqBoostsChange (notification: NSNotification) {
        // Expect notification.object to be a EQBoosts struct value
        guard let eqBoosts = notification.object as? EQBoosts else {
            AppLog.error ("eqBoostsChange: missing or invalid eqBoosts value in userInfo")
            return
        }
            
        self.audioSettings.eqBoosts = eqBoosts
        applyAudioSettings (audioSettings: self.audioSettings)
    }
    
    // Setup self.audioFile, if needed
    // return true if audioFile is already set, or successfully setup. Else return false
    private func setupAudioFile () -> Bool {
        guard audioFile == nil else { return true }
        
        do {
            self.audioFile = try AVAudioFile (forReading: fileURL)
            return true
        } catch {
            AppLog.error ("Failed to read audio file: \(error)")
            self.audioFile = nil
            return false
        }
        
    }
    
    private func installTrackingTap () {
        if trackingTapInstalled { return }
        guard let engine else { return }
        
        let mixerNode = engine.mainMixerNode
        let format = mixerNode.outputFormat (forBus: 0)
        
        // The tap code does not run on the main thread. Instead on "Audio render thread". So need to be careful to not access
        // the playerNode which could at the same time be accessed on the main thread. So access only local 'self' variables.
        mixerNode.installTap (onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, time in
            guard let self = self else { return }

            // Count rendered frames
            let frameLength = AVAudioFramePosition (buffer.frameLength)
            self.currentFramePosition += frameLength
        }

        trackingTapInstalled = true
    }
    
    private func uninstallTrackingTap () {
        trackingTapInstalled = false
        
        guard let engine else { return }
        
        let mixerNode = engine.mainMixerNode
        mixerNode.removeTap (onBus: 0)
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
    // The full engine pipeline targeted is as follows:
    // Audio Source
    //    ↓
    // Pre-Gain / Volume Normalization
    //    ↓
    // Equalizer (EQ) [Done]
    //   ↓
    // Virtual Bass (EQ) (for small speakes) [Done]
    //   ↓
    // Compressor (optional but powerful)
    //    ↓
    // Delay [Done]
    //    ↓
    // Reverb [Done]
    //    ↓
    // Limiter / Peak Protection
    //    ↓
    // Output Volume
    // Return True if new Engine setup, False if not
    private func setupEngine () {
        guard engine == nil, playerNode == nil else { return }
        
        // Create and attach audio engine components
        let newEngine = AVAudioEngine ()
        let newPlayerNode = AVAudioPlayerNode ()
        
        let newEQUnit = getAVAudioUnitEQ ()

        let newReverbUnit = AVAudioUnitReverb ()
        // logAudioUnit (audioUnit: newReverbUnit)

        // some defaults for reverb Unit
        newReverbUnit.loadFactoryPreset (.mediumRoom)
        newReverbUnit.wetDryMix = 0
        
        let newDelayUnit = AVAudioUnitDelay ()
        
        // Some defaults for delay Unit
        newDelayUnit.delayTime = 0.02       // 200 ms
        newDelayUnit.wetDryMix = 15         // mostly dry
        newDelayUnit.feedback = 10          // minimal echo
        
        let provider = VirtualBassAudioUnitProvider ()
        let newVirtualBassUnit = provider.avUnit

        newEngine.attach (newPlayerNode)
        newEngine.attach (newEQUnit)
        newEngine.attach (newReverbUnit)
        newEngine.attach (newDelayUnit)
        if let newVirtualBassUnit {
            newEngine.attach (newVirtualBassUnit)
        }

        // First provide the raw music to the EQ unit, to shape the raw signal
        newEngine.connect (newPlayerNode, to: newEQUnit, format: nil)
        
        // Delay before reverb
        newEngine.connect (newEQUnit, to: newDelayUnit, format: nil)
        if let newVirtualBassUnit {
            newEngine.connect (newEQUnit, to: newVirtualBassUnit, format: nil)
            newEngine.connect (newVirtualBassUnit, to: newReverbUnit, format: nil)
        } else {
            newEngine.connect (newDelayUnit, to: newReverbUnit, format: nil)
        }
        newEngine.connect (newReverbUnit, to: newEngine.mainMixerNode, format: nil)

        newEngine.prepare ()

        self.engineSampleRate = newEngine.outputNode.outputFormat (forBus: 0).sampleRate

        self.engine = newEngine
        self.playerNode = newPlayerNode
        self.eqUnit = newEQUnit
        self.reverbUnit = newReverbUnit
        self.delayUnit = newDelayUnit
        self.virtualBassUnit = newVirtualBassUnit
        
        applyAudioSettings (audioSettings: audioSettings)
        
        if !didRegisterObservers {
            NotificationCenter.default.addObserver (self, selector: #selector(self.audioLocationChange(notification:)), name: .audioLocationChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.speakerTypeChange(notification:)), name: .speakerTypeChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.eqBoostsChange(notification:)), name: .eqBoostsChange, object: nil)
            didRegisterObservers = true
        }

    }
    
    // Invalidate current schedule generation and cancel playback; completions from the prior
    // generation will be ignored by the token check in the completion handler.
    private func stopPlayerNode () {
        guard let playerNode else { return }
        scheduleStopToken &+= 1
        playerNode.stop ()
        playerNode.reset ()
    }
    
    private func completionHandler () {
        AppLog.info ("✅ Natural completion")
        FinishedPlayingNotifier.shared.raiseNotification ()
    }
    
    public func prepareToPlay () -> Bool {
        // First ensure audio file is ready
        if !setupAudioFile () { return false }
        
        setupEngine ()
        
        self.currentFramePosition = AVAudioFramePosition (0.0)

        return true
    }

    public func play (userInitiated: Bool, audioSettings: AudioSettings? = nil) {
        // guard let playerNode else { return }
        // if playerNode.isPlaying { return }
        playAt (atFrame: currentFramePosition, userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    // PlayAt from given frame position
    private func playAt (atFrame: AVAudioFramePosition, userInitiated: Bool = true, audioSettings: AudioSettings? = nil) {
        if let audioSettings {
            self.audioSettings = audioSettings
        }
        
        guard let engine, let playerNode, let audioFile else { return }
        
        if !engine.isRunning {
            do {
                let session = AVAudioSession.sharedInstance ()
                
                try session.setCategory (.playback, mode: .default)
                try session.setActive (true)
            } catch {
                AppLog.error ("AVAudioEnginePlayerManager: Could not set category or activate session - \(error)")
            }

            do {
                try engine.start ()
            } catch {
                AppLog.error ("AVAudioEnginePlayerManager: Could not start engine - \(error)")
            }
        }
        
        installTrackingTap ()

        var startingFrame = atFrame
        var remainingFrames = audioFile.length - startingFrame
        
        // In the edge case of remainingFrames = 0, scheduleSegment crashes.
        if remainingFrames <= 0 {
            remainingFrames = 1
            startingFrame = audioFile.length - 1
        }
        
        stopPlayerNode ()
        
        // Capture the current generation token; the completion will only be honored if this matches
        // the token at completion time (i.e., no intervening stop/reset occurred).
        let stopToken = scheduleStopToken
        
        self.isScheduledCompletionExpected = true

        // Define a main-queue handler that safely accesses self
        let handleCompletionOnMain: () -> Void = { [weak self] in
            guard let self = self else { return }
            // Main-thread classification: ignore completions from canceled generations, then consult expectation.
            guard stopToken == self.scheduleStopToken else { return }
            if self.isScheduledCompletionExpected {
                self.completionHandler ()
                self.isScheduledCompletionExpected = false
            } else {
                AppLog.info ("⚠️ Completion ignored (expectation was false) — non‑natural/spurious")
            }
        }

        playerNode.scheduleSegment (audioFile, startingFrame: startingFrame, frameCount: AVAudioFrameCount(remainingFrames), at: nil, completionCallbackType: .dataPlayedBack) {  _ in
            // Do not capture `self` here; just enqueue the pre-defined main-queue closure.
            OperationQueue.main.addOperation (handleCompletionOnMain)
        }
        
        playerNode.play ()
        NotificationCenter.default.post (name: .avAudioEnginePlayer, object: nil)   // notification name defined in PlayerType
    }
    
    // PlayAt from atTime in seconds
    public func playAt (atTime: Double, userInitiated: Bool = true, audioSettings: AudioSettings? = nil) {
        guard let audioFile else { return }
        let fileSampleRate = audioFile.processingFormat.sampleRate
        self.currentFramePosition = AVAudioFramePosition (atTime * fileSampleRate)

        playAt (atFrame: self.currentFramePosition, userInitiated: userInitiated, audioSettings: audioSettings)
    }
    
    public func isPlaying () -> Bool {
        return playerNode?.isPlaying ?? false
    }
    
    public func pause (userInitiated: Bool) {
        guard let playerNode else { return }
        playerNode.pause ()
        
        self.engine?.stop ()
        uninstallTrackingTap ()
        
        if !userInitiated {
            // We don’t consider a later completion as natural
            self.isScheduledCompletionExpected = false
        }
    }
    
    public func stop () {
        self.isScheduledCompletionExpected = false
        
        if didRegisterObservers {
            NotificationCenter.default.removeObserver (self, name: .audioLocationChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .speakerTypeChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .eqBoostsChange, object: nil)
            didRegisterObservers = false
        }
        guard let engine = engine, let playerNode = playerNode else { return }
        
        uninstallTrackingTap ()

        // Stop playback
        stopPlayerNode ()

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
        
        if let virtualBassUnit {
            engine.detach (virtualBassUnit)
        }
        self.virtualBassUnit = nil
        
        // Stop and nil engine
        engine.stop ()
        self.engine = nil
    }

    public func getCurrentTime  () -> TimeInterval {
        let currentTime = Double (currentFramePosition) / engineSampleRate
        return currentTime > 0.0 ? currentTime : 0.0
    }
} // AudioEnginePlayerManager
