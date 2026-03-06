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
    case .Plane:
        eqGains[SUB_BASS] = addDecibels (eqGains[SUB_BASS], 5.0)
        eqGains[BASS] = addDecibels (eqGains[BASS], 3.0)
        eqGains[LOW_MID] = addDecibels (eqGains[LOW_MID], 2.0)
        eqGains[MID] = addDecibels (eqGains[MID], 1.0)
        eqGains[HIGH_MID] = addDecibels (eqGains[HIGH_MID], 1.0)
        eqGains[PRESENCE] = addDecibels (eqGains[PRESENCE], 0.0)
        eqGains[BRILLIANCE] = addDecibels (eqGains[BRILLIANCE], -2.0)
        eqGains[AIR] = addDecibels (eqGains[AIR], 3.0)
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
