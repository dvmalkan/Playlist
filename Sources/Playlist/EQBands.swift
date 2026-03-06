//
//  EQBands.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/6/26.
//

import AVFoundation

// We consider breaking down a full spectrum frequency range into 8 bands as follows:
// * Low Frequencies (20 Hz - 250 Hz): Bass sounds, foundational in music genres like electronic and hip-hop.
// Within this we consider two ranges - the Sub-bass range & the Bass range as follows:
//      ** Sub-bass (20-60 Hz):
//      Higher gains to emphasize deep bass, which adds warmth and fullness, particularly effective indoors and in cars.
//      This range is critical for genres like hip-hop and electronic music.
//      ** Bass (60-250 Hz):
//      Substantial boost to enhance the presence of kick drums and bass guitars, giving a solid foundation to the track.
//      It's important to balance the bass without causing muddiness.
// * Mid Frequencies (250 Hz - 4 kHz): Contains most vocal sounds and many instruments, crucial for clarity in speech and music.
// Within this we consider three ranges, cumulatively called the Vocal range - The Low-mid range, Mid range and High-Mid range as follows:
//      ** Low Mid Frequencies (250-1000 Hz):
//      Moderate boosts ensure fullness in the sound, enhancing lower vocal resonance and instrument richness without overwhelming
//      the overall mix. It is crucial for clarity & so its essential to avoid excessive boosts that can create resonance or harshness.
//      ** Mid Frequencies (1000-2000 Hz):
//      This range is critical for vocal clarity and instrument articulation. A balanced boost ensures that speech and melodies
//      can be easily understood. It is also crucial for clarity & so its essential to avoid excessive boosts.
//      ** High Mid Frequencies (2000-4000 Hz):
//      Slight boosts here maintain intelligibility and provide presence. This range is essential for clarifying speech in
//      group settings or noisy environments.
//      Slightly increased gains to help vocals and snare drums stand out. This range helps achieve intelligibility in dialogue
//      and clarity for sounds that cut through the mix.
// * High Frequencies (4 kHz - 20 kHz): Adds brightness and detail, enhancing experiences in music and film.
//      Adjustments focus on adding sparkle and detail without causing harshness, maintaining overall sound quality and clarity.
//      This is important in bringing detail to high-frequency instruments like cymbals and pianos.
// Within this we consider three ranges, cumulatively called the Treble range. The Presence range, Brilliance range and Air range as follows:
//      ** Presence (4000-6000 Hz):
//      Presence refers to the clarity and definition of vocals and instruments.
//      It highlights elements that make sounds more prominent in a mix, enhancing their intelligibility.
//      Increasing presence can help vocals stand out, making them more easily understood, especially in busy mixes
//      where multiple instruments are playing simultaneously.
//      ** Brilliance (6000-12000 Hz):
//      Brilliance signifies the higher frequencies that contribute to a sound’s sparkle and excitement.
//      It enhances the brightness without causing harshness.
//      Boosting brilliance can make music feel more alive and engaging, giving cymbals and high-frequency instruments a lively quality.
//      ** Air (12000-20000 Hz):
//      Air refers to the subtle high frequencies that add openness and space to a sound. It creates a sense of depth and ambiance.
//      Increasing air can help create a feeling of spaciousness in a mix, often making it sound more three-dimensional and
//      less compressed.

// To summarize, the Components of Full Spectrum are broken into eight bands as follows:
// (a) Two low frequency band for bass - Sub-bass & bass.
// (b) Three mid-range frequency bands for vocal - Low-mid, Mid, and High-mid
// (c) Three high frequency band for treble - Presence, Brilliance and Air

let NUM_EQ_BANDS = 8
let SUB_BASS = "sub-bass`"
let BASS = "bass"
let LOW_MID = "low-mid"
let MID = "mid"
let HIGH_MID = "high-mid"
let PRESENCE = "presence"
let BRILLIANCE = "brilliance"
let AIR = "air"

public func getAVAudioUnitEQ () -> AVAudioUnitEQ {
    return AVAudioUnitEQ (numberOfBands: NUM_EQ_BANDS)
}

// Return an array of 8 floats representing Sub-bass, Bass, Low-mid, Mid, High-mid, Presence, Brilliance & Air bands of an EQ Unit
public func getEQBandFrequences () -> [Float] {
    
    // Return the bands frequencies at the center of its lower and upper frequency values
    return [
        (20.0 + 60.0) / 2.0,        // Sub-bass
        (60.0 + 250.0) / 2.0,       // Bass
        (250.0 + 1000.0) / 2.0,     // Low-mid
        (1000.0 + 2000.0) / 2.0,    // Mid
        (2000.0 + 4000.0) / 2.0,    // High-mid
        (4000.0 + 6000.0) / 2.0,    // Presence
        (6000.0 + 12000.0) / 2.0,   // Brilliance
        (12000.0 + 20000.0) / 2.0   // Air
        ]
}

// Considerations for Speaker Type
// ===============================
// iPhone: Slight boosts in sub-bass and high frequencies help compensate for the limited physical space of the device
//         while maintaining vocal clarity.
// Built-in (iPad/MacBook): A balanced adjustment, with minimal boosts to maintain fidelity in a variety of listening contexts.
// Headphones: Enhanced low and high frequencies allow for a more immersive and detailed experience,
//          catering to personal listening preferences.
// Bluetooth: General boosts in low frequencies help compensate for potential compression in audio transmission,
//          while keeping mids balanced.
// Car Speakers: Increased bass helps overcome road noise and offers a more robust sound, along with slight boosts
//          in the midrange for clarity.
// AirPlay External: Similar to iPhone settings but with increased presence and brilliance since these speakers
//          often have better acoustic properties, enhancing detailed listening.
//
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

func adjustEQGains (speakerType: AudioOutput, audioLocation: AudioLocation, groupListening: Bool, boostFactor: Float) -> [String: Float] {
    var eqGains: [String: Float] = [
        SUB_BASS: 0.0, BASS: 0.0,
        LOW_MID: 0.0, MID: 0.0, HIGH_MID: 0.0,
        PRESENCE: 0.0, BRILLIANCE: 0.0, AIR: 0.0
    ]
    
    // Base gains based on speaker type. See discussion above.
    // SPEAKER TYPE     SUB-BASS    BASS    LOW-MID MID     HIGH-MID    PRESENCE    BRILLIANCE  AIR
    // iPhone           +2 dB       0 dB    -1 dB   0 dB    +1 dB       +2 dB       +3 dB       +2 dB
    // Built-In         0 dB        +1 dB    0 dB   0 dB    +2 dB       +2 dB       +1 dB       +1 dB
    // Headphones       +3 dB       +2 dB    0 dB   0 dB    +1 dB       +2 dB       +4 dB       +3 dB
    // Bluetooth        +2 dB       +1 dB    0 dB   0 dB    +1 dB       +1 dB       +2 dB       +1 dB
    // Car Speakers     +3 dB       +3 dB    +1 dB  0 dB    +1 dB       0 dB        +1 dB       -1 dB
    // AirPlayExternal  +2 dB       +1 dB    0 dB   0 dB    +2 dB       +3 dB       +2 dB       +2 dB
    
    if audioLocation != .Default {
        switch speakerType {
        case .PhoneSpeaker:
            eqGains[SUB_BASS] = 2.0; eqGains[BASS] = 0.0
            eqGains[LOW_MID] = -1.0; eqGains[MID] = 0.0; eqGains[HIGH_MID] = 1.0
            eqGains[PRESENCE] = 2.0; eqGains[BRILLIANCE] = 3.0; eqGains[AIR] = 2.0
        case .BuiltInSpeaker:
            eqGains[SUB_BASS] = 0.0; eqGains[BASS] = 1.0
            eqGains[LOW_MID] = 0.0; eqGains[MID] = 0.0; eqGains[HIGH_MID] = 2.0
            eqGains[PRESENCE] = 2.0; eqGains[BRILLIANCE] = 1.0; eqGains[AIR] = 1.0
        case .Headphone:
            eqGains[SUB_BASS] = 3.0; eqGains[BASS] = 2.0
            eqGains[LOW_MID] = 0.0; eqGains[MID] = 0.0; eqGains[HIGH_MID] = 1.0
            eqGains[PRESENCE] = 2.0; eqGains[BRILLIANCE] = 4.0; eqGains[AIR] = 3.0
        case .BluetoothSpeaker:
            eqGains[SUB_BASS] = 2.0; eqGains[BASS] = 1.0
            eqGains[LOW_MID] = 1.0; eqGains[MID] = 2.0; eqGains[HIGH_MID] = 1.0
            eqGains[PRESENCE] = 2.0; eqGains[BRILLIANCE] = 4.0; eqGains[AIR] = 3.0
        case .CarSpeaker:
            eqGains[SUB_BASS] = 3.0; eqGains[BASS] = 3.0
            eqGains[LOW_MID] = 1.0; eqGains[MID] = 0.0; eqGains[HIGH_MID] = 1.0
            eqGains[PRESENCE] = 0.0; eqGains[BRILLIANCE] = 1.0; eqGains[AIR] = -1.0
        case .AirPlayExternal:
            eqGains[SUB_BASS] = 2.0; eqGains[BASS] = 1.0
            eqGains[LOW_MID] = 0.0; eqGains[MID] = 0.0; eqGains[HIGH_MID] = 2.0
            eqGains[PRESENCE] = 3.0; eqGains[BRILLIANCE] = 2.0; eqGains[AIR] = 2.0
        }
    }
    
    // Adjust gains based on location. See discussion above.
    // LOCATION TYPE    SUB-BASS    BASS    LOW-MID     MID     HIGH-MID    PRESENCE    BRILLIANCE  AIR
    // Indoor           +3 dB       +2 dB   +2 dB       0 dB    +1 dB       +2 dB       0 dB        +2 dB
    // IndoorNight      +2 dB       +1 dB   +1 dB       0 dB    +1 dB       +1 dB       -1 dB       +1 dB
    // Outdoor          +4 dB       +3 dB   +2 dB       +1 dB   +2 dB       +2 dB       +1 dB       +3 dB
    // Car              +3 dB       +4 dB   +3 dB       +1 dB   0 dB        +1 dB       0 dB        +2 dB
    // Plane            +5 dB       +3 dB   +2 dB       +1 dB   +1 dB       0 dB        -2 dB       +3 dB
    switch audioLocation {
    case .Default:
        // Nothing to do
        break
    case .Indoor:
        eqGains[SUB_BASS] = addDecibels (eqGains[SUB_BASS], 3.0)
        eqGains[BASS] = addDecibels (eqGains[BASS], 2.0)
        eqGains[LOW_MID] = addDecibels (eqGains[LOW_MID], 2.0)
        eqGains[MID] = addDecibels (eqGains[MID], 0.0)
        eqGains[HIGH_MID] = addDecibels (eqGains[HIGH_MID], 1.0)
        eqGains[PRESENCE] = addDecibels (eqGains[PRESENCE], 2.0)
        eqGains[BRILLIANCE] = addDecibels (eqGains[BRILLIANCE], 0.0)
        eqGains[AIR] = addDecibels (eqGains[AIR], 2.0)
    case .IndoorNight:
        eqGains[SUB_BASS] = addDecibels (eqGains[SUB_BASS], 2.0)
        eqGains[BASS] = addDecibels (eqGains[BASS], 1.0)
        eqGains[LOW_MID] = addDecibels (eqGains[LOW_MID], 1.0)
        eqGains[MID] = addDecibels (eqGains[MID], 0.0)
        eqGains[HIGH_MID] = addDecibels (eqGains[HIGH_MID], 1.0)
        eqGains[PRESENCE] = addDecibels (eqGains[PRESENCE], 1.0)
        eqGains[BRILLIANCE] = addDecibels (eqGains[BRILLIANCE], -1.0)
        eqGains[AIR] = addDecibels (eqGains[AIR], 1.0)
    case .Outdoor:
        eqGains[SUB_BASS] = addDecibels (eqGains[SUB_BASS], 4.0)
        eqGains[BASS] = addDecibels (eqGains[BASS], 3.0)
        eqGains[LOW_MID] = addDecibels (eqGains[LOW_MID], 2.0)
        eqGains[MID] = addDecibels (eqGains[MID], 1.0)
        eqGains[HIGH_MID] = addDecibels (eqGains[HIGH_MID], 2.0)
        eqGains[PRESENCE] = addDecibels (eqGains[PRESENCE], 2.0)
        eqGains[BRILLIANCE] = addDecibels (eqGains[BRILLIANCE], 1.0)
        eqGains[AIR] = addDecibels (eqGains[AIR], 3.0)
    case .Car:
        eqGains[SUB_BASS] = addDecibels (eqGains[SUB_BASS], 3.0)
        eqGains[BASS] = addDecibels (eqGains[BASS], 4.0)
        eqGains[LOW_MID] = addDecibels (eqGains[LOW_MID], 3.0)
        eqGains[MID] = addDecibels (eqGains[MID], 1.0)
        eqGains[HIGH_MID] = addDecibels (eqGains[HIGH_MID], 0.0)
        eqGains[PRESENCE] = addDecibels (eqGains[PRESENCE], 1.0)
        eqGains[BRILLIANCE] = addDecibels (eqGains[BRILLIANCE], 0.0)
        eqGains[AIR] = addDecibels (eqGains[AIR], 2.0)
    }
    
    // Adjust gains for group listening. Needs more work
    if groupListening {
        eqGains[LOW_MID] = addDecibels (eqGains[LOW_MID], 2.0)
        eqGains[MID] = addDecibels (eqGains[MID], 2.0)
    }
    
    eqGains[SUB_BASS] = boostGain (eqGains[SUB_BASS], boostFactor: boostFactor)
    eqGains[BASS] = boostGain (eqGains[BASS], boostFactor: boostFactor)
    eqGains[LOW_MID] = boostGain (eqGains[LOW_MID], boostFactor: boostFactor)
    eqGains[MID] = boostGain (eqGains[MID], boostFactor: boostFactor)
    eqGains[HIGH_MID] = boostGain (eqGains[HIGH_MID], boostFactor: boostFactor)
    eqGains[PRESENCE] = boostGain (eqGains[PRESENCE], boostFactor: boostFactor)
    eqGains[BRILLIANCE] = boostGain (eqGains[BRILLIANCE], boostFactor: boostFactor)
    eqGains[AIR] = boostGain (eqGains[AIR], boostFactor: boostFactor)

    return eqGains
}

// This function is based on eq bands = 5
private func getEQGainValuesOld (audioLocation: AudioLocation, audioOutput: AudioOutput, groupListening: Bool) -> [Float] {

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

let DELTA_FLOAT: Float = 0.000001

// It is important to note that Decibels is a logarithmic scale.
func boostGain (_ originalGain: Float?, boostFactor: Float) -> Float {
    guard let originalGain else { return 0.0 }
    
    // If the originalGain is 0, then return 0. Do not apply boostFactor.
    if fabsf (originalGain) <= DELTA_FLOAT { return originalGain }
    
    // If boostFactor is effectively 1.0, return the original gain unchanged
    if fabsf (boostFactor - 1.0) <= DELTA_FLOAT { return originalGain }
    
    // Guard against non-positive boost factors; treat as no change
    if boostFactor <= 0 { return originalGain }
    
    // Convert linear amplitude multiplier to dB: gain_dB = 10.0 * log10(multiplier)
    // The factor of 10 is applied because decibels are a logarithmic unit based on a power ratio.
    let gainInDb = 10.0 * log10f(boostFactor)
    return originalGain + gainInDb
}

/// Converts decibel value to linear power
private func decibelToLinear (_ dB: Float) -> Float {
    let linear = powf(Float(10.0), abs(dB) / Float(10.0))
    return dB >= 0 ? linear : -linear
}

/// Converts linear power to decibel value
private func linearToDecibel (_ linear: Float) -> Float {
    // Treat very small magnitudes as zero to avoid -inf from log10(0)
    if fabsf(linear) <= DELTA_FLOAT { return 0.0 }
    
    let magnitude = fabsf(linear)
    let sign: Float = linear >= 0 ? 1.0 : -1.0
    let dB = Float(10.0) * log10f(magnitude)
    return sign * dB
}

/// Adds two decibel values. If dB1 or dB2 is negative, then we consider it as a subtraction operation.
private func addDecibels (_ dB1: Float?, _ dB2: Float) -> Float {
    guard let dB1 else { return dB2 }
    
    let linear1 = decibelToLinear (dB1)
    let linear2 = decibelToLinear (dB2)
    let totalLinear = linear1 + linear2
    return linearToDecibel (totalLinear)
}
