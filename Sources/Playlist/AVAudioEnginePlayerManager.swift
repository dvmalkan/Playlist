//
//  AVAudioEnginePlayerManager.swift
//  Playlist
//
//  Created as a high-fidelity alternative to AVAudioPlayerManager.
//

import AVFoundation
import UIKit
import MyUtilLib


// Considerations for Indoor Room Acoustics
// ========================================
// Furniture and Soft Materials: Soft furnishings can absorb sound, resulting in a loss of bass.
//     Assuming a fair amount of soft furnishings, increase bass gain.
// Room Shape and Size: Smaller rooms with hard walls may create standing waves and resonances.
//      It might be beneficial to cut certain low and mid frequencies to reduce boominess.
// Speaker Positioning: Placement of speakers in the room affects how sound waves interact.
//      Adjusting gain can help compensate for distance from walls or corners that may amplify certain frequencies.
// Listening Position: We consider two situations
//  (a) Personal listening - here we consider that the listener is close to the speaker.
//  (b) Group listenining - here we consider a group of listeners who are somewhat farther away from the listener.
//      If the listener is further away, slightly stronger mid and high frequencies can improve clarity.
// Considerations for Indoor Night time Acoustics
// ==============================================
// The basic room conditions do not change, but assumption is that user is getting ready to sleep and wants soothing music conditions.
// Considerations for Outdoor Acoustics
// ====================================
// Outdoor listening requires careful consideration of ambient noise, distance, sound projection, weather conditions, content type,
// and listener comfort.
// Tailoring EQ settings to enhance clarity and adjust for environmental challenges is essential for an enjoyable listening experience.
// * Ambient Noise: Outdoor environments often have varying levels of background noise (traffic, wind, people).
//     Boost frequencies that help the sound cut through this noise, particularly mid and upper frequencies.
// Strategies to Manage Ambient Sound
// Managing ambient sound involves adjusting EQ settings (boosting mids/highs and reducing bass), positioning speakers effectively,
//      increasing volume judiciously, and potentially using physical barriers or adaptive software features.
//      These strategies will help ensure a more enjoyable listening experience outdoors.
// ** Adjusting EQ Settings
//      Boost Mid and High Frequencies: Enhancing mid (500 Hz - 2 kHz) and upper-mid (2 kHz - 4 kHz) frequencies
//         helps audio cut through background noise, making dialogue and details more prominent.
//      Reduce Bass Frequencies: Lowering bass frequencies (60 Hz - 250 Hz) can prevent distortion and allow
//         the clarity of vocals and instruments to shine through without becoming overwhelming.
// ** Sound Source Positioning
//      Direct the Speaker Towards the Listener: Positioning the device so that the speaker faces towards the listener can
//          enhance sound projection and make it easier to hear against ambient noise.
//      Minimize Distance from Listener: Keeping the device close will ensure sound reaches the listener effectively
//          without significant loss.
// ** Volume Control
//      Increase Overall Volume: Raising the volume sufficiently can help overcome ambient sounds but be cautious to
//          avoid distortion, especially from smaller speakers.
// ** Use of Sound Isolation Techniques
//      Physical Barriers: Sitting against a wall or using objects (like blankets) to help reduce ambient noise can create
//          a more controlled listening environment.
// ** Windbreaks: If wind noise is an issue, position yourself where natural obstacles can provide a barrier
// ** Use of Software Enhancements
//      Apps/Equalizers: Some audio apps offer specific features for outdoor listening or noise cancellation that can help refine sound
//          to better suit the environment.
// ** Adaptive Sound Algorithms: Certain devices have built-in sound adjustment features that analyze the ambient environment and
//      adjust EQ settings accordingly.
// ** Content Selection
//      Choose Content Wisely: Select music or audio that is rich in mid and high frequencies, as they tend to cut through ambient
//          noise more effectively. Genres with clear vocals or soft melodies can be more enjoyable in noisy settings.
// * Distance from Source: Listeners may be further away from the speaker compared to indoor settings.
//     Increase the overall volume and enhance clarity in crucial frequencies to ensure sound travels effectively.
// * Sound Projection: Sound dissipates quickly outdoors, making it harder for listeners positioned further away to hear clearly.
//     Adjust EQ settings to ensure that sound is well-distributed, particularly enhancing frequencies that carry well, like mids and highs.
// * Temperature and Humidity: Weather conditions can affect sound quality (e.g., humidity may absorb higher frequencies).
//     Consider enhancing treble frequencies to compensate for any loss due to atmospheric conditions.
// * Type of Content: Different types of audio content (music, dialogue, podcasts) may require tailored EQ settings.
//     Tailor settings based on whether the focus is on music (more bass) or spoken word (more mid frequencies).
// * Listener Comfort: Outdoor settings may involve various listeners with different preferences.
//      Aim for a balanced sound that appeals to a wider audience while avoiding harshness that can lead to listener fatigue.

private func getEQGainValues (audioLocation: AudioLocation, audioOutput: AudioOutput, groupListening: Bool) -> [Float] {

    switch audioLocation {
        
    case .Default:
        switch audioOutput {
        case .PhoneSpeaker: return [0,0,0,0,0]
        case .BuiltInSpeaker: return [0,0,0,0,0]
        case .Headphone: return [0,0,0,0,0]
        case .BluetoothSpeaker: return [0,0,0,0,0]
        case .CarSpeaker: return [0,0,0,0,0]
        case .AirPlayExternal: return [0,0,0,0,0]
        }
    case .Indoor:
        // See above for Indoor considerations. Focus on increasing low range, decrease mid range.
        // Consider base gain values of [3.0-5.0, 1.0-3.0, 2.0-4.0, 2.0-4.0, 1.0-3.0]
        switch audioOutput {
        case .PhoneSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listeners is somewhat higher.
                // Bass Range +2-3 dB = Boost for fullness in sound that may be lost in the greater room environment.
                // Low-Mid +2 dB = Slight boost to enhance vocal clarity without muddiness in a reflective space.
                // Mid +2-4 dB = Maintains clarity, ensuring vocals and instruments are prominent amid reflections.
                // Upper-Mid +2-3 dB = Ensures articulation remains clear, compensating for acoustic variations in the room.
                // High +2-4 dB = Brightens the sound to cut through ambient noise and room reflections.
                return [2.5, 2.0, 3.0, 2.5, 3.0]
            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass Range +1-2 dB = Slight boost for warmth, but avoid heaviness that can resonate in the hand.
                // Low-Mid Range +1 dB = Minimal boost to prevent muddiness while maintaining clarity in vocals and instruments.
                // Mid Range +3-5 dB =  Increased gain for clarity and intelligibility, essential for close listening.
                // Upper-Mid +3 dB = Enhanced articulation, as sound perception can vary greatly when held.
                // High Range +1-2 dB = Maintains brightness and detail without overwhelming brightness.
                return [1.5, 1.0, 4.0, 3.0, 1.5]
            }
            
        case .BuiltInSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listeners is somewhat higher.
                // Bass +3-5 dB = Enhances the fullness and impact of sound; ensures bass can be felt across the room.
                // Low-Mid +2-3 dB = Maintains clarity in voices and instruments; prevents muddiness while ensuring warmth.
                // Mid +4-5 dB = Increases presence and intelligibility, crucial for dialogue and lead sounds in group settings.
                // Upper-Mid +3-4 dB = Enhances articulation, ensuring vocals are clear even at a distance.
                // High +3-5 dB = Adds brightness and detail; helps cut through ambient noise, ensuring clarity for all listeners.
                return [4.0, 2.5, 4.5, 3.5, 4.0]
            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass +1-3 dB = Subtle enhancement to add warmth without overwhelming the sound.
                // Low-Mid +1-2 dB = Minimal boost to retain clarity in voices and instruments; avoid muddiness.
                // Mid +3-5 dB = Increased gain for vocal clarity, making dialogue and lyrics more intelligible.
                // Upper-Mid +3-4 dB = Enhances articulation; important for speech and lead instruments when close.
                // High +2-4 dB = Maintains brightness and detail without causing fatigue or harshness.
                return [2.0, 1.5, 3.5, 3.5, 3.0]
            }
            
        case .Headphone:
            // Still less aggressive. Headphones are expected to be full-range
            return [1,0.5,0,0.5,0.5]
        case .BluetoothSpeaker:
            // Most Bluetooth speakers boos bass & upper mids.
            return [0.5,0,0,0.5,0.5]
        case .CarSpeaker:
            // To consider cabin noise
            return [1,-0.5,0,1,0.5]
        case .AirPlayExternal:
            // Same as .Headphone. Expected to be full-range
            return [1,0.5,0,0.5,0.5]
        }
    case .IndoorNight:
        switch audioOutput {
        case .PhoneSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listener is somewhat higher.
                // Bass -1-0 dB = Slight reduction to avoid overpowering bass that may detract from clarity in a group setting.
                // Low-Mid +0+1 dB = Maintain clarity in vocals and prevent muddiness.
                // Mid +3-5 dB = Increased gain essential for clear communication and intelligibility among group listeners.
                // Upper-Mid +1-3 dB = Boost for articulation, ensuring sound clarity across the room.
                // High -1-0 dB = Slight reduction to soften brightness and avoid harshness, ensuring a comfortable listening experience.
                return [-0.5, 0.5, 4.0, -2.0, -0.5]
            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass -3-1 dB = Reducing bass significantly helps eliminate any overpowering sounds, creating a gentle warmth.
                // Low-Mid -2-1 dB = Moderate reduction prevents muddiness while ensuring clarity in vocals and instruments.
                // Mid +0-1 dB = Light boost for clarity, ensuring soothing sounds without harshness.
                // Upper-Mid -2-1 dB = Reduces any sharpness, maintaining articulation while ensuring a softer listening experience.
                // High -3-2 dB = Significant reduction to minimize brightness and provide a more relaxing sound environment.
                return [-2.0, -1.5, 0, -1.5, -2.5]
            }
            
        case .BuiltInSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listener is somewhat higher.
                // Bass -2-0 dB = Slight reduction to keep bass subtle, avoiding distractions and enhancing warmth.
                // Low-Mid -1-0 dB = Minimal reduction to maintain clarity in vocals and avoid muddiness while providing warmth.
                // Mid +2-4 dB = Increased gain for vocal clarity, ensuring that dialogue and soft sounds are easily heard.
                // Upper-Mid +1-2 dB = Light boost for articulation, making it easier for the group to understand speech.
                // High -2-1 dB = Reducing the high frequencies to ensure a relaxed listening environment without harshness.
                return [-1.0, -0.5, 3.0, 1.5, -1.5]
            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass -1-0 dB = Reducing bass slightly to ensure it remains subtle and does not distract or overwhelm.
                // Low-Mid +0+1 dB = Maintain clarity and warmth, avoiding muddiness in vocals and instruments.
                // Mid +1-2 dB = Light boost for clarity, supporting dialogue while keeping it soothing.
                // Upper-Mid 0-1 dB  =   Minimal boost to ensure articulation without introducing sharpness.
                // High -3-1 dB = More significant reduction to soften brightness and create a gentle listening environment.
                return [-0.5, 0.5, 1.5, 0.5, -2]
            }
            
        case .Headphone: return [1,0.5,0,-1,-1.5]
        case .BluetoothSpeaker: return [0.5,0,0,-1,-1]
        case .CarSpeaker: return [1,-1,0,-0.5,-1]
        case .AirPlayExternal: return [1,0.5,0,-1,-1]
        }
    case .Outdoor:
        switch audioOutput {
        case .PhoneSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listener is somewhat higher.
                // Bass -2-0 dB = Slight reduction to avoid distortion; keeps bass subtle and focused on maintaining clarity.
                // Low-Mid 0-1 dB = Minimal boost to retain warmth in vocals and instruments without muddiness.
                // Mid +4-6 dB = Increased gain for vocal clarity, making it easier for the group to understand dialogue and lyrics.
                // Upper-Mid +2-4 dB = Boost to enhance articulation, ensuring detail is heard despite background noise.
                // High 0-1 dB = Maintaining brightness and detail without overwhelming the listener.
                return [-1.0, 0.5, 5.0, 3.0, 0.5]
            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass -2-0 dB = Slight reduction to prevent distortion and keep bass from overwhelming the sound; focuses on clarity.
                // Low-Mid 0-1 dB = A small boost to maintain vocal warmth without muddiness, ensuring dialogue is clear.
                // Mid +3-5 dB = Increased gain for clarity and intelligibility, crucial for cutting through background noise.
                // Upper-Mid +2-4 dB = Boost to enhance articulation, making it easier for listeners to hear speech and details.
                // High 0-1 dB = Keeping treble frequencies balanced to maintain brightness without causing fatigue.
                return [-1.0, 0.5, 4.0, 3.0, 0.5]
            }
            
        case .BuiltInSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listener is somewhat higher.
                // Bass -3-1 dB = Further reduction to prevent distortion and overpowering bass, focusing on clarity for all listeners.
                // Low-Mid 0-1 dB = Maintain warmth without muddiness, keeping responses neutral.
                // Mid +4-6 dB = Increased gain for vocal clarity, ensuring everyone can understand speech and dialogue regardless of background noise.
                // Upper-Mid +3-5 dB = Boost to enhance articulation, critical for making sounds distinct in a group setting.
                // High -2-0 dB = Slight reduction to soften brightness, ensuring the sound is comfortable for extended listening.
                return [-2.0, 0.5, 5.0, 4.0, -1.0]
            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass -2-0 dB = Reduction to avoid distortion and overpowering sound, keeping it warm but not overwhelming.
                // Low-Mid 0-1 dB = Minimal boost to retain vocal warmth without muddiness; adds clarity for soft sounds.
                // Mid +3-5 dB = Increased gain for clarity and intelligibility, important for vocals and dialogue.
                // Upper-Mid +1-3 dB = Light boost to enhance articulation, ensuring important details are not lost outdoors.
                // High -1-0 dB = Slight reduction to soften brightness, creating a more comfortable listening experience.
                return [-1.0, -0.5, 4.0, 2.0, -0.5]
            }
            
        case .Headphone: return [0.5,-0.5,0,1.5,1.5]
        case .BluetoothSpeaker: return [0,-1,0,2,1.5]
        case .CarSpeaker: return [0.5,-1.5,0,1.5,1]
        case .AirPlayExternal: return [0.5,-0.5,0,1.5,1.5]
        }
    case .Car:
        switch audioOutput {
            
        case .PhoneSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listener is somewhat higher.
                // Bass -1-0 dB = Slight reduction to prevent distortion and maintain clarity for all listeners.
                // Low-Mid 0-1 dB = Minimal boost to retain vocal warmth and avoid muddiness, ensuring clarity.
                // Mid +4-5 dB = Increased gain for vocal clarity, making dialogue and important sounds intelligible.
                // Upper-Mid +2-4 dB = Boost to enhance articulation, ensuring everyone in the group can hear details clearly.
                // High -1-0 dB = Slight reduction to soften brightness, preventing listener fatigue while maintaining detail.
                return [-0.5, 0.5, 4.5, 3.0, -0.5]
            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass +1-3 dB = Slight boost to add warmth and fullness, compensating for low-end loss due to road noise.
                // Low-Mid 0-1 dB = Minimal boost to maintain warmth and clarity in vocals, preventing muddiness.
                // Mid +3-5 dB = Increased gain for clarity and intelligibility, crucial for dialogues and important sounds.
                // Upper-Mid +2-4 dB = Boost to enhance articulation and ensure details are perceivable despite ambient noise.
                // High 0-1 dB = Keeping treble frequencies balanced to maintain brightness without fatigue.
                return [2.0, 0.5, 4.0, 3.0, 0.5]
            }
            
        case .BuiltInSpeaker:
            if groupListening {
                // Group listening - assume distance of speaker to listener is somewhat higher.
                // Bass -1-0 dB = Slight reduction to keep bass subtle for clarity and avoid overpowering sound.
                // Low-Mid 0-1 dB = Minimal boost to maintain warmth in vocals without muddiness.
                // Mid +4-5 dB = Increased gain for vocal clarity, making it easier for everyone to hear dialogue.
                // Upper-Mid +3-4 dB = Boost to enhance articulation, ensuring that all listeners can hear important details.
                // High -1-0 dB = Slight reduction to soften brightness, providing a more comfortable experience.`
                return [-0.5, 0.5, 4.5, 3.5, -0.5]

            } else {
                // Personal listening - assume distance of speaker to listener is low.
                // Bass +1-2 dB = Slight boost to add warmth and fullness, enhancing personal enjoyment without distortion.
                // Low-Mid 0-1 dB = Minimal boost to retain clarity in vocals, avoiding muddiness.
                // Mid 3-5 dB = Increased gain for clarity and intelligibility, crucial for personal listening.
                // Upper-Mid +2-3 dB = Boost to enhance articulation, ensuring details are clearly heard.
                // High 0-1 dB = Keeping brightness balanced while avoiding listener fatigue.
                return [1.5, 0.5, 4.0, 2.5, 0.5]
            }
            
        case .Headphone: return [1,-1,0,1,0.5]
        case .BluetoothSpeaker: return [0,-2,0,1.5,0.5]
        case .CarSpeaker: return [2.5,-2.5,0,1,0.5]
        case .AirPlayExternal: return [2,-1.5,0,1,0.5]
        }
    }
}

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
private func applyAudioSettings (audioSettings: AudioSettings, reverbUnit: AVAudioUnitReverb, delayUnit: AVAudioUnitDelay, eqUnit: AVAudioUnitEQ) {
    
    let audioLocation = audioSettings.audioLocation
    let audioOutput = audioSettings.audioOutput
    
    AppLog.info ("Applying mode: \(audioLocation) for output: \(audioOutput)")
    
    let eqGains = getEQGainValues (audioLocation: audioLocation, audioOutput: audioOutput, groupListening: audioSettings.groupListening)
    
    AppLog.info ("Got EQGain Values: \(eqGains)")
    
    // ---- Final EQ (Additive) ----
    for i in 0...4 {
        // eqUnit.bands[i].gain = eqGains[i] + eqOffsets[i]
        eqUnit.bands[i].gain = eqGains[i] * audioSettings.audioBoostScale
    }
    
    var (reverbPreset, reverbWetDryMix) = audioLocation.getReverbUnitFactors ()
    var (delayWetDryMix, delayTime) = audioLocation.getDelayUnitFactors ()
    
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
    private var audioSettings: AudioSettings
    
    private var currentFramePosition = AVAudioFramePosition (0.0)      // Set by pause () to determine from where to restart playing
    private var playAtFromFrame = AVAudioFramePosition (0.0)        // Set by playAt () to store from where playing started
    private var engineSampleRate: Double = 0.0
    private var isCountingFrames: Bool = false
    
    private var didRegisterObservers = false

    public init (fileURL: URL) {
        self.fileURL = fileURL
        self.audioSettings = AudioSettings (audioLocation: .Default, audioOutput: .BuiltInSpeaker, groupListening: false, boostScale: 1.0)
    }
    
    deinit {
        if didRegisterObservers {
            NotificationCenter.default.removeObserver (self, name: .audioLocationChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .audioOutputChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .audioBoostScaleChange, object: nil)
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
        
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit else {
            AppLog.error ("audioLocationChange: audio units not available to update")
            return
        }
        
        applyAudioSettings (audioSettings: self.audioSettings, reverbUnit: reverbUnit, delayUnit: delayUnit, eqUnit: eqUnit)
    }
    
    @objc func audioOutputChange (notification: NSNotification) {
        // Expect notification.object to be an AudioOutput value
        guard let audioOutput = notification.object as? AudioOutput else {
            AppLog.error ("audioOutputChange: missing or invalid audioOutput in userInfo")
            return
        }
        // Update local play settings
        self.audioSettings.audioOutput = audioOutput
        
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit else {
            AppLog.error ("audioOutputChange: audio units not available to update")
            return
        }
        
        // Apply output-specific EQ profile before mode adjustments
        let frequencies = audioOutput.getEQFrequencies ()
        initializeEQUnit (frequencies: frequencies, to: eqUnit)
        
        applyAudioSettings (audioSettings: self.audioSettings, reverbUnit: reverbUnit, delayUnit: delayUnit, eqUnit: eqUnit)
    }
    
    @objc func audioBoostScaleChange (notification: NSNotification) {
        // Expect notification.object to be a Float value
        guard let audioBoostScale = notification.object as? Float else {
            AppLog.error ("audioBoostScaleChange: missing or invalid boost scale change value in userInfo")
            return
        }
            
        // Apply to currently installed units if available
        guard let reverbUnit = self.reverbUnit, let delayUnit = self.delayUnit, let eqUnit = self.eqUnit else {
            AppLog.error ("audioOutputChange: audio units not available to update")
            return
        }
        
        // Update local play settings
        self.audioSettings.audioBoostScale = audioBoostScale
        
        applyAudioSettings (audioSettings: self.audioSettings, reverbUnit: reverbUnit, delayUnit: delayUnit, eqUnit: eqUnit)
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
        
        let audioOutput = audioSettings.audioOutput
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

        if !didRegisterObservers {
            NotificationCenter.default.addObserver (self, selector: #selector(self.audioLocationChange(notification:)), name: .audioLocationChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.audioOutputChange(notification:)), name: .audioOutputChange, object: nil)
            NotificationCenter.default.addObserver (self, selector: #selector(self.audioBoostScaleChange(notification:)), name: .audioBoostScaleChange, object: nil)
            didRegisterObservers = true
        }

        // First provide the raw music to the EQ unit, to shape the raw signal
        newEngine.connect (newPlayerNode, to: newEQUnit, format: nil)
        
        // Delay before reverb
        newEngine.connect (newEQUnit, to: newDelayUnit, format: nil)
        newEngine.connect (newDelayUnit, to: newReverbUnit, format: nil)
        
        newEngine.connect (newReverbUnit, to: newEngine.mainMixerNode, format: nil)

        newEngine.prepare ()

        self.engineSampleRate = newEngine.outputNode.outputFormat (forBus: 0).sampleRate
        
        applyAudioSettings (audioSettings: audioSettings, reverbUnit: newReverbUnit, delayUnit: newDelayUnit, eqUnit: newEQUnit)
        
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
    
    public func play (audioSettings: AudioSettings? = nil) {
        guard let playerNode else { return }
        if playerNode.isPlaying {
            return
        }
        // Ensure audio file is ready
        setupAudioFile()
        
        playAt (atFrame: currentFramePosition, audioSettings: audioSettings)
    }
    
    // PlayAt from given frame position
    private func playAt (atFrame: AVAudioFramePosition, audioSettings: AudioSettings? = nil) {
        if let audioSettings {
            self.audioSettings = audioSettings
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
    public func playAt (atTime: Double, audioSettings: AudioSettings? = nil) {
        setupAudioFile ()
        
        guard let audioFile else { return }
        let fileSampleRate = audioFile.processingFormat.sampleRate
        let playAtFramePosition = AVAudioFramePosition (atTime * fileSampleRate)
        
        playAt (atFrame: playAtFramePosition, audioSettings: audioSettings)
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
        if didRegisterObservers {
            NotificationCenter.default.removeObserver (self, name: .audioLocationChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .audioOutputChange, object: nil)
            NotificationCenter.default.removeObserver (self, name: .audioBoostScaleChange, object: nil)
            didRegisterObservers = false
        }
        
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
    }

    public func getCurrentTime  () -> TimeInterval {
        let currentTime = Double (currentFramePosition) / engineSampleRate
        return currentTime > 0.0 ? currentTime : 0.0
    }
}

