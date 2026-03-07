//
//  AudioLocation.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

import Foundation
import AVFoundation

public enum AudioLocation: String, CaseIterable, Identifiable {
    
    // ... The discussion in this section needs to be externsively review...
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
    //
    // Summary:
    // Indoor: Slightly enhanced low mid-bass frequencies help create warmth without overwhelming the mix,
    //      while a boost in air and presence adds clarity.
    // Indoor Night: A more subdued adjustment reduces potential fatigue in quieter settings, focusing on softer presence.
    // Outdoor: In an outdoor setting, enhancing lower and mid frequencies compensates for ambient noise.
    //      This ensures a fuller sound experience.
    // Car: Car interiors are typically bass-heavy due to close walls and noise; hence, boosting bass and low mid frequencies
    //      helps overcome that. Presence adjustments maintain vocal clarity.
    // Plane: Noise cancellation is crucial here; sub-bass and bass boosts help compensate for engine noise, while reducing
    //      brilliance removes harshness from high frequencies.

    public var id: String { self.rawValue }
    
    case Default = "Default"
    case Indoor = "Indoor"
    case IndoorNight = "IndoorNight"
    case Outdoor = "Outdoor"
    case Car = "Car"
    case Plane = "Plane"

    // Location based EQ gain is different from speaker EQ because it compensates for acoustic environments rather than
    // hardware limitations.
    // Environment acoustics mainly affect:
    // * bass buildup or loss
    // * mid clarity
    // * high-frequency absorption
    // * background noise masking
    //
    // LOCATION          [SUB,BASS]     [LOWMID,MID,HIMID]     [PRES,BRILL,AIR]
    // Indoor            [-1,-1]        [-1,0,1]               [1,0,0]
    // IndoorNight       [-2,-1]        [-1,0,1]               [1,0,0]
    // Outdoor           [1,1]          [0,1,1]                [2,2,1]
    // Car               [-2,-2]        [-1,0,1]               [1,1,0]
    // Plane             [-3,-2]        [0,1,2]                [2,1,0]
    //
    // Explanation of the values based on the eq band groups:
    // | Band       | Frequency | Perceptual Role            |
    // | ---------- | --------- | -------------------------- |
    // | Sub-bass   | 20 Hz     | Deep bass energy           |
    // | Bass       | 60 Hz     | Punch / weight             |
    // | Low-mid    | 250 Hz    | Warmth / muddiness         |
    // | Mid        | 1000 Hz   | Body of vocals/instruments |
    // | High-mid   | 2000 Hz   | Clarity / articulation     |
    // | Presence   | 4000 Hz   | Vocal intelligibility      |
    // | Brilliance | 6000 Hz   | Detail                     |
    // | Air        | 12000 Hz  | Sparkle / openness         |
    // | ---------- | --------- | -------------------------- |
    //
    // # 1. Indoor
    // Typical environments:
    // * living rooms
    // * offices
    // * bedrooms
    // Characteristics:
    // * reflections from walls
    // * moderate bass reinforcement
    // * slight high-frequency absorption
    // ### Sub-bass −1 dB
    // Rooms reinforce low frequencies due to standing waves.
    // Cutting slightly prevents boomy resonance.
    // ### Bass −1 dB
    // Many indoor rooms exaggerate 80–150 Hz.
    // Small reduction tightens bass.
    // ### Low-mid −1 dB
    // Furniture and walls often create mud around 300–500 Hz.
    // Cut improves clarity.
    // ### Mid 0 dB
    // This band carries instrument body, usually not heavily affected by room acoustics.
    // ### High-mid +1 dB
    // Reflections blur articulation; slight boost restores clarity.
    // ### Presence +1 dB
    // Improves speech intelligibility in reflective rooms.
    // ### Brilliance 0 dB
    // Most indoor environments neither strongly absorb nor amplify this band.
    // ### Air 0 dB
    // Neutral to avoid harshness.
    //
    // # 2. Indoor Night
    // Same acoustics as indoor but with lower listening volume.
    // Human hearing loses bass and treble at low levels (Fletcher-Munson effect).
    // ### Sub-bass −2 dB
    // Very low frequencies can disturb others at night.
    // Reducing prevents rumble transmission through walls.
    // ### Bass −1 dB
    // Maintains clarity while preventing bass bleed.
    // ### Low-mid −1 dB
    // Reduces muddiness at low listening levels.
    // ### Mid 0 dB
    // Maintains natural tonal balance.
    // ### High-mid +1 dB
    // Improves intelligibility at quieter playback.
    // ### Presence +1 dB
    // Speech and vocals remain clear even at low volume.
    // ### Brilliance 0 dB
    // Avoid boosting hiss or noise floor.
    // ### Air 0 dB
    // Neutral.
    //
    // # 3. Outdoor
    // Outdoor listening has no room reflections and background noise.
    // ### Sub-bass +1 dB
    // Bass energy disperses quickly outdoors.
    // Small boost restores weight.
    // ### Bass +1 dB
    // Compensates for loss of acoustic reinforcement.
    // ### Low-mid 0 dB
    // This range usually carries well outdoors.
    // ### Mid +1 dB
    // Boost ensures instruments remain audible over ambient noise.
    // ### High-mid +1 dB
    // Improves articulation in open environments.
    // ### Presence +2 dB
    // Critical for speech intelligibility outdoors.
    // ### Brilliance +2 dB
    // Adds perceived detail lost due to distance.
    // ### Air +1 dB
    // Enhances openness.
    //
    // # 4. Car
    // Even with speaker compensation, the vehicle cabin acoustics still affect sound.
    // ### Sub-bass −2 dB
    // Cars amplify deep bass through cabin gain.
    // Cut reduces boominess.
    // ### Bass −2 dB
    // Prevents resonance from car panels and interior materials.
    // ### Low-mid −1 dB
    // Car cabins often emphasize 300–500 Hz, creating muddiness.
    // ### Mid 0 dB
    // Maintains tonal balance.
    // ### High-mid +1 dB
    // Helps overcome **road noise masking**.
    // ### Presence +1 dB
    // Improves vocal clarity.
    // ### Brilliance +1 dB
    // Adds detail without harsh reflections.
    // ### Air 0 dB
    // Windshield reflections can exaggerate extreme highs.
    //
    // # 5. Plane
    // Aircraft cabins introduce:
    // * loud broadband noise
    // * heavy low-frequency rumble
    // * strong mid masking
    // ### Sub-bass −3 dB
    // Aircraft engines produce strong low-frequency rumble.
    // Cut avoids masking.
    // ### Bass −2 dB
    // Prevents muddy bass under cabin noise.
    // ### Low-mid 0 dB
    // Maintains warmth.
    // ### Mid +1 dB
    // Improves intelligibility through engine noise.
    // ### High-mid +2 dB
    // Critical for **speech clarity in noisy environments**.
    // ### Presence +2 dB
    // Enhances vocal intelligibility.
    // ### Brilliance +1 dB
    // Adds detail without emphasizing hiss.
    // ### Air 0 dB
    // Extreme highs are masked by cabin noise anyway.
    //
    // # Why Location EQ Gains Are Small
    // All adjustments stay roughly within:
    // -3 dB to +2 dB
    // This is intentional because location EQ should:
    // * subtly adapt to environment
    // * avoid strong coloration
    // * work consistently across many devices
    // Major tonal shaping should come from:
    // * speaker compensation
    // * content analysis
    // * dynamic processing
    //
    // Summary
    // Location EQ compensates for environmental acoustics:
    // | Environment | Main Goal               |
    // | ----------- | ----------------------- |
    // | Indoor      | reduce room boom        |
    // | IndoorNight | reduce disturbance      |
    // | Outdoor     | restore clarity & highs |
    // | Car         | reduce cabin bass       |
    // | Plane       | overcome engine noise   |
    // | ----------- | ----------------------- |

    public func getEQGains () -> EQGains {
        switch self {
            
        case .Default:
            return EQGains (
                subBass: 0, bass: 0,
                lowMid: 0, mid: 0, highMid: 0,
                presence: 0,brilliance: 0, air: 0)

        case .Indoor:
            // Indoor            [-1,-1]        [-1,0,1]               [1,0,0]
            return EQGains (
                subBass: -1, bass: -1,
                lowMid: -1, mid: 0, highMid: 1,
                presence: 1,brilliance: 0, air: 0)

        case .IndoorNight:
            // IndoorNight       [-2,-1]        [-1,0,1]               [1,0,0]
            return EQGains (
                subBass: -2, bass: -1,
                lowMid: -1, mid: 0, highMid: 1,
                presence: 1, brilliance: 0, air: 0)

        case .Outdoor:
            // Outdoor           [1,1]          [0,1,1]                [2,2,1]
            return EQGains (
                subBass: 1, bass: 1,
                lowMid: 0, mid: 1, highMid: 1,
                presence: 2, brilliance: 2, air: 1)

        case .Car:
            // Car               [-2,-2]        [-1,0,1]               [1,1,0]
            return EQGains (
                subBass: -2, bass: -2,
                lowMid: -1, mid: 0, highMid: 1,
                presence: 1, brilliance: 1, air: 0)

        case .Plane:
            // Plane             [-3,-2]        [0,1,2]                [2,1,0]
            return EQGains (
                subBass: -3, bass: -2,
                lowMid: 0, mid: 1, highMid: 2,
                presence: 1, brilliance: 1, air: 0)
        }
    }

    public func getReverbUnitFactors () -> (preset: AVAudioUnitReverbPreset, wetDryMix: Float) {
        
        var preset: AVAudioUnitReverbPreset
        var wetDryMix: Float = 0
        
        // open func loadFactoryPreset(_ preset: AVAudioUnitReverbPreset)
        
        switch self {
            
        case .Default:
            preset = .mediumRoom
            wetDryMix = 0
            
        case .Indoor:
            // 20% to 30% for warmth and richness.
            preset = .mediumRoom
            wetDryMix = 25
            
        case .IndoorNight:
            // 10% to 20% for a calming experience.
            preset = .mediumRoom
            wetDryMix = 15
            
        case .Outdoor:
            // Has very little reflections.
            preset = .largeHall
            wetDryMix = 8
            
        case .Car:
            // 15% to 25% to enhance fullness while preserving intelligibility.
            preset = .smallRoom
            wetDryMix = 20
            
        case .Plane:
            // 15% to 25% to enhance fullness while preserving intelligibility.
            preset = .mediumHall
            wetDryMix = 18
        }
        
        return (preset: preset, wetDryMix: wetDryMix)
    }
    
    public func getDelayUnitFactors () -> (wetDryMix: Float, delayTime: Float?) {
        var wetDryMix: Float = 0
        var delayTime: Float? = nil
        
        switch self {
            
        case .Default:
            wetDryMix = 0
            
        case .Indoor:
            // A delay can create a sense of space without overwhelming the direct sound, suitable for music or dialogue.
            // a shorter delay of 50 to 100 ms helps maintain a sense of closeness and clarity.
            // Wet/Dry Mix: 20% to 30%
            // Delay Time: 50 ms to 100 ms
            wetDryMix = 20
            delayTime = 0.075
            
        case .IndoorNight:
            // A shorter delay time adds subtle enhancement without creating an echo effect, promoting a relaxing atmosphere.
            // Slightly longer delays (80 to 160 ms) create a cozy ambiance without being overly echoing.
            // Wet/Dry Mix: 10% to 20%
            // Delay Time: 80 ms to 160 ms
            wetDryMix = 12
            delayTime = 0.10

        case .Outdoor:
            // Slightly longer delays (100 to 200 ms) help simulate natural reverb caused by large spaces.
            // Wet/Dry Mix: 5% to 15%
            // Delay Time: 100 ms to 200 ms
            wetDryMix = 8
            delayTime = 0.15
            
        case .Car:
            // Delay can muddy speech in a car
            wetDryMix = 0
            delayTime = nil
            
        case .Plane:
            // Delay conflicts with engine noise
            wetDryMix = 0
            delayTime = nil
        }
        
        return (wetDryMix: wetDryMix, delayTime: delayTime)
    }
        
} // AudioLocation

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class AudioLocationModel : Equatable, ObservableObject {
    public private(set) var audioLocationList: [AudioLocation]
    public private(set) var currentAudioLocation: AudioLocation
    
    init (audioLocationList: [AudioLocation], currentAudioLocation: AudioLocation) {
        self.audioLocationList = audioLocationList
        self.currentAudioLocation = currentAudioLocation
    }
    
    private func setCurrentFrom (audioLocation: AudioLocation, propagateChange: Bool = false) {
        if self.currentAudioLocation == audioLocation { return }
        self.currentAudioLocation = audioLocation
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .audioLocationChange, object: audioLocation)
        }
    }
    
    // This function is internal by design. Use the PlaylistSettings to set current AudioLocation for public access.
    func setCurrentFrom (rawValue: String, propagateChange: Bool = false) throws {
        for audioLocation in self.audioLocationList {
            if audioLocation.rawValue != rawValue { continue }
            
            setCurrentFrom (audioLocation: audioLocation, propagateChange: propagateChange)
            return
        }
        // If rawValue cannot be matched, then default to .Original
        setCurrentFrom (audioLocation: .Default, propagateChange: propagateChange)
    }
    
    // Return the list of stored AudioLocation's and the current AudioLocation
    public static func load () -> AudioLocationModel {
        let audioLocationList = AudioLocation.allCases
        let currentAudioLocation = audioLocationList[0]
        
        let audioLocationModel = AudioLocationModel (audioLocationList: audioLocationList, currentAudioLocation: currentAudioLocation)
        return audioLocationModel
    }
    
    // Conform to Equatable
    public static func == (lhs: AudioLocationModel, rhs: AudioLocationModel) -> Bool {
        return lhs.currentAudioLocation == rhs.currentAudioLocation
    }
}
public extension Notification.Name {
    static let audioLocationChange = Notification.Name ("audioLocationChange")
}
