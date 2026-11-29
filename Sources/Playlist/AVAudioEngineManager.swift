//
//  AVAudioEnginePlayerManager.swift
//  Playlist
//
//  Created as a high-fidelity alternative to AVAudioPlayerManager.
//

import AVFoundation
import MyUtilLib
import Atomics

#if os(iOS)

private final class ScheduleState: Sendable {
    let completionExpected = ManagedAtomic<Bool> (true)
}

@available(iOS 15.0, *)
// AVAudioEngineManager works in conjunction with AVAudioFileManager to play an AVAudioFile.
// Typically, there are only few instances of an AVAudioEngineManager, each instance having a specific purpose.
// Each AVAudioEngineManager instance manages one AVAudioEngine instance.
public class AVAudioEngineManager {
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var audioFile: AVAudioFile?

    private var timePitchUnit: AVAudioUnitTimePitch?
    private var eqUnit: AVAudioUnitEQ?
    private var reverbUnit: AVAudioUnitReverb?
    private var delayUnit: AVAudioUnitDelay?
    private var virtualBassUnit: AVAudioUnit?
    private var vocalReductionUnit: AVAudioUnit?

    private var audioSettings: AudioSettings
    
    private var currentFramePosition = AVAudioFramePosition (0.0)
    
    private var engineSampleRate: Double = 0.0
    
    private var didRegisterObservers = false
    private var trackingTapInstalled = false
    
    // This is required to let some asynchronous elements of the app initialization to finish, before the engine can be started up.
    private var needsInitialEngineDelay = true
    
    // Expectation for a natural end of the currently scheduled segment.
    // - Set to true immediately before scheduleSegment (same generation as the captured token).
    // - Set to false whenever we cancel the schedule (stop/reset) or handle a non-user pause
    //   that does not resume.
    // There is one instance of ScheduleState for each ScheduleSegment to ensure that states across
    // ScheduleSegments do not get mixed up. All reads/writes occur on the main queue.
    private var currentScheduleState: ScheduleState?

    public init () {
        self.audioSettings = AudioSettings (audioLocation: .Default, speakerType: .BuiltInSpeaker, eqBoosts: EQBoosts (), vocalReductionFactor: 1.0, pitchAdjustmentFactor: 0.0, speedAdjustmentFactor: 1.0)
        
        setupEngine ()
    }
    
    deinit {
        if didRegisterObservers {
            NotificationCenter.default.removeObserver (self, name: .audioLocationChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .speakerTypeChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .eqBoostsChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .vocalReductionFactorChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .pitchAdjustmentFactorChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .speedAdjustmentFactorChange, object: nil)
        }
    }
    
    private func applyAudioSettings (audioSettings: AudioSettings) {
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit, let timePitchUnit = self.timePitchUnit else {
            AppLog.error ("applyAudioSettings: audio units not available to update")
            return
        }
        
        let audioLocation = audioSettings.audioLocation
        let speakerType = audioSettings.speakerType
        let eqBoosts = audioSettings.eqBoosts
        let vocalReductionFactor = audioSettings.vocalReductionFactor
        let pitchAdjustmentFactor = audioSettings.pitchAdjustmentFactor
        let speedAdjustmentFactor = audioSettings.speedAdjustmentFactor

        timePitchUnit.pitch = pitchAdjustmentFactor
        timePitchUnit.rate = speedAdjustmentFactor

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
            let clampedDelayTime = min (0.20, max (0.03, delayTime))
            delayUnit.delayTime = TimeInterval (clampedDelayTime)
        }
        
        let auVirtualBassUnit = virtualBassUnit?.auAudioUnit as? VirtualBassAudioUnit
        if let auVirtualBassUnit {
            auVirtualBassUnit.isActive = eqBoosts.bass != 0.0 && (speakerType == .PhoneSpeaker || speakerType == .BuiltInSpeaker)
        }
        
        let auVocalReductionUnit = vocalReductionUnit?.auAudioUnit as? VocalReductionAudioUnit
        if let auVocalReductionUnit {
            auVocalReductionUnit.reduction = vocalReductionFactor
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
    
    @objc func vocalReductionFactorChange (notification: NSNotification) {
        // Expect notification.object to be a Float value
        guard let vocalReductionFactor = notification.object as? Float else {
            AppLog.error ("vocalReductionFactorChange: missing or invalid vocalReductionFactor value in userInfo")
            return
        }
            
        self.audioSettings.vocalReductionFactor = vocalReductionFactor
        applyAudioSettings (audioSettings: self.audioSettings)
    }

    @objc func pitchAdjustmentFactorChange (notification: NSNotification) {
        // Expect notification.object to be a Float value
        guard let pitchAdjustmentFactor = notification.object as? Float else {
            AppLog.error ("pitchAdjustmentFactorChange: missing or invalid pitchAdjustmentFactor value in userInfo")
            return
        }
            
        self.audioSettings.pitchAdjustmentFactor = pitchAdjustmentFactor
        applyAudioSettings (audioSettings: self.audioSettings)
    }

    @objc func speedAdjustmentFactorChange (notification: NSNotification) {
        // Expect notification.object to be a Float value
        guard let speedAdjustmentFactor = notification.object as? Float else {
            AppLog.error ("speedAdjustmentFactorChange: missing or invalid speedAdjustmentFactor value in userInfo")
            return
        }
            
        self.audioSettings.speedAdjustmentFactor = speedAdjustmentFactor
        applyAudioSettings (audioSettings: self.audioSettings)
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
        
        if let engine {
            let mixerNode = engine.mainMixerNode
            mixerNode.removeTap (onBus: 0)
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
    // The full engine pipeline targeted is as follows:
    // Audio Source
    //    ↓
    // Pre-Gain / Volume Normalization [TBD]
    //    ↓
    // Pitch / Speed Control [Done]
    //    ↓
    // Equalizer (EQ) [Done]
    //   ↓
    // Voice Reduction Factor [Done]
    //   ↓
    // Virtual Bass (EQ) (for small speakes) [Done]
    //   ↓
    // Compressor (optional but powerful) [TBD]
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
        
        let newTimePitchNode = AVAudioUnitTimePitch ()
        let newEQUnit = getAVAudioUnitEQ ()
        
        let newReverbUnit = AVAudioUnitReverb ()
        // some defaults for reverb Unit
        newReverbUnit.loadFactoryPreset (.mediumRoom)
        newReverbUnit.wetDryMix = 0
        
        let newDelayUnit = AVAudioUnitDelay ()
        // Some defaults for delay Unit
        newDelayUnit.delayTime = 0.02       // 200 ms
        newDelayUnit.wetDryMix = 15         // mostly dry
        newDelayUnit.feedback = 10          // minimal echo
        
        let virtualBassProvider = VirtualBassAudioUnitProvider ()
        let newVirtualBassUnit = virtualBassProvider.avUnit
        
        let vocalReductionProvider = VocalReductionAudioUnitProvider ()
        let newVocalReductionUnit = vocalReductionProvider.avUnit

        newEngine.attach (newPlayerNode)
        newEngine.attach (newTimePitchNode)
        newEngine.attach (newEQUnit)
        newEngine.attach (newReverbUnit)
        newEngine.attach (newDelayUnit)
        if let newVirtualBassUnit {
            newEngine.attach (newVirtualBassUnit)
        }
        if let newVocalReductionUnit {
            newEngine.attach (newVocalReductionUnit)
        }

        // First provide the raw music to the time-pitch unit
        newEngine.connect (newPlayerNode, to: newTimePitchNode, format: nil)
        
        // Provide the raw music to the EQ unit, to shape the raw signal
        newEngine.connect (newTimePitchNode, to: newEQUnit, format: nil)
        
        // Connect vocalreduction, and then delay
        if let newVocalReductionUnit {
            newEngine.connect (newEQUnit, to: newVocalReductionUnit, format: nil)
            newEngine.connect (newVocalReductionUnit, to: newDelayUnit, format: nil)
        } else {
            newEngine.connect (newEQUnit, to: newDelayUnit, format: nil)
        }
        
        // Connect newVirtualBass, and then reverb
        if let newVirtualBassUnit {
            newEngine.connect (newDelayUnit, to: newVirtualBassUnit, format: nil)
            newEngine.connect (newVirtualBassUnit, to: newReverbUnit, format: nil)
        } else {
            newEngine.connect (newDelayUnit, to: newReverbUnit, format: nil)
        }
        
        newEngine.connect (newReverbUnit, to: newEngine.mainMixerNode, format: nil)

        newEngine.prepare ()

        self.engine = newEngine
        self.playerNode = newPlayerNode
        self.timePitchUnit = newTimePitchNode
        self.eqUnit = newEQUnit
        self.reverbUnit = newReverbUnit
        self.delayUnit = newDelayUnit
        self.virtualBassUnit = newVirtualBassUnit
        self.vocalReductionUnit = newVocalReductionUnit

        applyAudioSettings (audioSettings: audioSettings)
        
        if !didRegisterObservers {
            NotificationCenter.default.addObserver (self, selector: #selector(self.audioLocationChange(notification:)), name: .audioLocationChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.speakerTypeChange(notification:)), name: .speakerTypeChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.eqBoostsChange(notification:)), name: .eqBoostsChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.vocalReductionFactorChange(notification:)), name: .vocalReductionFactorChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.pitchAdjustmentFactorChange(notification:)), name: .pitchAdjustmentFactorChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.speedAdjustmentFactorChange(notification:)), name: .speedAdjustmentFactorChange, object: nil)
            didRegisterObservers = true
        }
    }
    
    // Invalidate current schedule generation and cancel playback; completions from the prior
    // generation will be ignored by the token check in the completion handler.
    private func stopPlayerNode () {
        guard let playerNode else { return }
        
        currentScheduleState?.completionExpected.store (false, ordering: .releasing)
        
        playerNode.stop ()
        playerNode.reset ()
    }
    
    private func prepareEngine () throws {
        do {
            if let engine, !engine.isRunning {
                let session = AVAudioSession.sharedInstance ()
                
                /*
                print("=== ENGINE START ===")
                print("session category:", session.category)
                print("session mode:", session.mode)
                print("session active:", session.isOtherAudioPlaying)
                print("sample rate:", session.sampleRate)
                print("route:", session.currentRoute)
                print("outputs:", session.currentRoute.outputs)
                 */
                
                // try session.setCategory (.playback, mode: .default)
                try session.setActive (true)
                
                if self.needsInitialEngineDelay {
                    // Introduce a slight delay to let the rest of the system catchup. The 0.1 sec is simply a guess.
                    Thread.sleep (forTimeInterval: 0.1)
                    self.needsInitialEngineDelay = false
                }

                try engine.start ()
            }
        } catch {
            AppLog.error ("AVAudioEngineManager: Could not activate for playback - \(error)")
            
            // error has type any Error
            let nsError = error as NSError

            if nsError.domain == NSOSStatusErrorDomain && nsError.code == AVAudioSession.ErrorCode.cannotInterruptOthers.rawValue {
                throw ErrorAVAudioFilePrepare.CannotInterruptOthers ("Cannot prepare engine. Possibly app is in background mode")
            } else {
                throw ErrorAVAudioFilePrepare.AudioEngineFailureUnknown ("Cannot prepare engine. Unknown error")
            }
        }
    }
    
    public func prepareToPlay (audioFile: AVAudioFile) throws {
        if self.audioFile != nil && self.audioFile != audioFile {
            self.stop ()
        }
        
        self.audioFile = audioFile
        
        try prepareEngine ()

        self.currentFramePosition = AVAudioFramePosition (0.0)
    }

    public func play (audioSettings: AudioSettings? = nil) {
        playAt (atFrame: currentFramePosition, audioSettings: audioSettings)
    }
    
    // PlayAt from given frame position
    private func playAt (atFrame: AVAudioFramePosition, audioSettings: AudioSettings? = nil) {
        if let audioSettings {
            self.audioSettings = audioSettings
        }
        
        guard let audioFile else { return }
        guard let playerNode else { return }
        
        // We need to call to prepareEngine here too as it may been stopped (as a result of a pause call).
        do {
            try prepareEngine ()
        } catch {
            // Not sure what to do here for failure.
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
        
        // Create state belonging specifically to this scheduleSegment call.
        let scheduleState = ScheduleState ()
        self.currentScheduleState = scheduleState

        // Define a main-queue handler that safely accesses self
        let handleCompletionOnMain: @Sendable () -> Void = {
            
            if scheduleState.completionExpected.load (ordering: .acquiring) {
                AppLog.info ("✅ Natural completion")
                FinishedPlayingNotifier.shared.raiseNotification ()
            } else {
                AppLog.info ("⚠️ Completion ignored")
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
    public func playAt (atTime: Double, audioSettings: AudioSettings? = nil) {
        guard let audioFile else { return }
        
        let fileSampleRate = audioFile.processingFormat.sampleRate
        self.currentFramePosition = AVAudioFramePosition (atTime * fileSampleRate)

        playAt (atFrame: self.currentFramePosition, audioSettings: audioSettings)
    }
    
    public func isPlaying (audioFile: AVAudioFile) -> Bool {
        if self.audioFile != audioFile { return false }
        guard let playerNode else { return false }
        return playerNode.isPlaying
    }
    
    public func pause (userInitiated: Bool) {
        // We need to pause both the playerNode and engine.
        // playerNode is paused to ensure that "isPlaying () function returns the current result.
        // engine is paused to ensure the NowPlaying shows correct pause/play state.
        if let playerNode {
            playerNode.pause ()
        }
        if let engine {
            engine.pause ()
        }
        
        uninstallTrackingTap ()
        
        if !userInitiated {
            // If the pause is not userInitiated, then the current scheduled segment must not be treated as
            // naturally completed.
            currentScheduleState?.completionExpected.store (false, ordering: .releasing)
        }
    }
    
    public func stop () {
        currentScheduleState?.completionExpected.store (false, ordering: .releasing)

        uninstallTrackingTap ()

        // Stop playback
        stopPlayerNode ()
        
        // Clear audioFile
        self.audioFile = nil
    }

    public func getCurrentTime () -> TimeInterval {
        if engineSampleRate <= 0.0 {
            if let engine {
                self.engineSampleRate = engine.outputNode.outputFormat (forBus: 0).sampleRate
            }
        }
            
        guard engineSampleRate > 0.0 else {
            AppLog.info ("⚠️ getCurrentTime: engineSampleRate is zero, cannot compute current time")
            return 0.0
        }

        let currentTime = Double (currentFramePosition) / engineSampleRate

        guard currentTime.isFinite, currentTime >= 0.0 else {
            AppLog.error ("⚠️ Invalid current time: frame = \(currentFramePosition), sampleRate = \(engineSampleRate), time = \(currentTime)")
            return 0.0
        }

        return currentTime
    }
    
} // AVAudioEnginePlayerManager

#endif
