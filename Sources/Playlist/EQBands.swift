//
//  EQBands.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/6/26.
//

import AVFoundation
import MyUtilLib

// Nature of the problem to be solved:
// ==================================
// In a digitally mastered song, the digital file itself does not degrade — a 16-bit/24-bit file will always reproduce the same sound.
// What changes dramatically is the perceived output quality depending on the playback environment.
// The degradation can be large. It is estimated that environment and playback system account for 60–90% of the perceived sound difference.
//
// ## 1. Listening Environment (Room Acoustics)
// Sound interacts with walls, ceilings, and objects.
// Typical issues:
// * Reflections smear stereo imaging
// * Standing waves exaggerate certain bass notes
// * Room modes create peaks/dips of ±10–20 dB
// * Echo/reverb reduces clarity
//
// Examples:
// * Studio control room: ±2–3 dB variation
// * Typical living room: ±10 dB
// * Car interior: ±15 dB or more
// That means **the tonal balance can change dramatically**, especially in bass.
//
// ## 2. Playback Hardware
// Different speakers reproduce frequency ranges differently.
// Typical frequency response:
//
// | Device          | Effective Range                  |
// | --------------- | -------------------------------- |
// | Studio monitors | 40 Hz – 20 kHz (fairly flat)     |
// | Good headphones | 20 Hz – 20 kHz                   |
// | Phone speaker   | ~300 Hz – 10 kHz                 |
// | Laptop speakers | ~200 Hz – 12 kHz                 |
// | Car speakers    | Depends heavily on car acoustics |
//
// Phone speakers lose almost all bass, so the mix balance changes.
//
// ## 3. Background Noise
// Typical ambient noise levels:
//
// | Environment | Noise Level |
// | ----------- | ----------- |
// | Studio      | 20–30 dB    |
// | Quiet home  | 35–45 dB    |
// | Office      | 50–60 dB    |
// | Car highway | 70–80 dB    |
// | Airplane    | 80–90 dB    |
// At 80 dB background noise, much of the dynamic range disappears.
//
// ## 4. Psychoacoustic Effects (Human Hearing)
// Ears themselves change perception.
//
// ### Fletcher–Munson Curves
// Humans hear **bass and treble differently at different volumes**.
// At low volume:
// * bass disappears
// * midrange dominates
// At high volume:
// * bass and treble appear stronger.
//
// ### Listener Position
// Move **30 cm in a room** and bass response can change **10 dB**.
//
// ## 5. Audio Processing by Devices
// Many playback systems modify the signal:
// Examples:
// * Car loudness compensation
// * Phone dynamic compression
// * Streaming normalization
// * Bluetooth codec loss (AAC/SBC)
//
// This can reduce:
// * transient punch
// * stereo width
// * dynamic range.
//
// ## Practical Estimate of Perceived Degradation
// Approximate effect compared to a studio reference:
//
// | Environment                     | Perceived Fidelity |
// | ------------------------------- | ------------------ |
// | Studio monitors in treated room | 100%               |
// | Good headphones                 | 85–95%             |
// | Good home speakers              | 70–85%             |
// | Car system                      | 60–80%             |
// | Laptop speakers                 | 40–60%             |
// | Phone speaker                   | 20–40%             |
//
// So the same song may sound 3–5× worse on poor playback systems*
//
// Solving the Audio degradation problem
// ======================================
// The goal is not to “remaster” the song but to apply small psychoacoustic corrections so the mix translates better across
// playback devices and playing environments.
//
// Considerations:
// * Car → boost mid clarity
// * Phone → add harmonic bass
// * Headphones → widen stereo
// This is similar to what Dolby, Apple Spatial Audio, and Spotify normalization do.
//
// # 1. Phone Speakers (Tiny Drivers)
// Phones cannot reproduce bass below ~250–300 Hz.
//
// **Typical correction**
// Bass instruments become audible via harmonics instead of fundamentals.
// | Adjustment        | Amount                   |
// | ----------------- | ------------------------ |
// | High-pass         | 120–180 Hz               |
// | Mid boost         | +2 to +4 dB (1–3 kHz)    |
// | Add harmonic bass | saturation at 150–250 Hz |
// | Stereo            | Collapse slightly        |
//
// Example:
// * Kick drum → heard through "click + harmonics"
// * Bass guitar → audible through upper harmonics.
//
// # 2. Laptop / Tablet Speakers
// * Weak bass
// * Boxy midrange
// * Limited stereo separation
//
// **Typical correction**
// | Adjustment                | Amount                    |
// | ------------------------- | ------------------------- |
// | Bass harmonic enhancement | subtle                    |
// | Cut muddy mids            | −2 to −3 dB at 250–400 Hz |
// | Presence boost            | +2 dB at 3–5 kHz          |
// | Stereo width              | slight widen              |
// | ------------------------- | ------------------------- |
//
// # 3. Car Audio Systems
// Car cabins create:
// * strong bass resonance
// * comb filtering
// * road noise masking mids
//
// **Typical correction**
// Boostg the 2–4 kHz region to improve vocal intelligibility over road noise.
// | Adjustment          | Amount                  |
// | ------------------- | ----------------------- |
// | Low-bass cut        | −2 to −4 dB below 60 Hz |
// | Low-mid cut         | −2 dB at 200–300 Hz     |
// | Presence boost      | +2 dB at 2–4 kHz        |
// | Dynamic compression | mild                    |
// | ------------------- | ----------------------- |
//
// # 4. Headphones / Earbuds
// Headphones lack **tural room crossfeed.
// This causes:
// * exaggerated stereo width
// * fatigue
// * unnatural separation.
//
// **Typical correction**
// Simulate natural speaker listening.
// | Adjustment | Amount                  |
// | ---------- | ----------------------- |
// | Crossfeed  | 5–10% L↔R blend         |
// | Low shelf  | −1 to −2 dB below 80 Hz |
// | High shelf | −1 dB above 10 kHz      |
// | ---------- | ----------------------- |
//
// # 5. Living Room Speakers
// Rooms exaggerate standing wave bass.
//
// Typical peaks:
// * 60 Hz
// * 80 Hz
// * 120 Hz
//
// **Typical correction**
// | Adjustment      | Amount             |
// | --------------- | ------------------ |
// | Bass tightening | −2 dB at 80–120 Hz |
// | High air boost  | +1 dB at 10–12 kHz |
// | Dynamic range   | leave intact       |
// | --------------- | ------------------ |
//
// # 6. Noisy Environments (Planes, Public Spaces)
// Noise masks:
// * bass
// * quiet details.
//
// Typical correction
// | Adjustment          | Amount           |
// | ------------------- | ---------------- |
// | Dynamic compression | medium           |
// | Mid boost           | +2 dB at 1–3 kHz |
// | Transient boost     | subtle           |
// | ------------------- | ---------------- |
//
// # Adaptive Matrix (Concept) to consider:
// Units roughly **dB adjustments**.
// | Output        | Bass | Low-Mid | Presence | Stereo    | Compression |
// | ------------- | ---- | ------- | -------- | --------- | ----------- |
// | Phone         | −3   | +1      | +3       | −10%      | Medium      |
// | Laptop        | −1   | −2      | +2       | +5%       | Light       |
// | Car           | −3   | −2      | +2       | 0         | Medium      |
// | Headphones    | −1   | 0       | 0        | crossfeed | None        |
// | Home speakers | −1   | −1      | +1       | 0         | None        |
// | Noisy env     | −1   | +1      | +3       | 0         | Medium      |
// | ------------- | ---- | ------- | -------- | --------- | ----------- |
//
// # Correction considerations: Make small corrections to Professional mastering:
// Typical mastering moves: ±0.5 to ±3 dB. Rarely more.
// Large EQ changes sound artificial.
//
// # Rather than static EQ, the best systems use: Psychoacoustic enhancement
// Examples:
// * harmonic bass synthesis
// * transient enhancement
// * crossfeed
// * loudness-dependent EQ.
// These maintain the **artist intent while improving translation**.


// Breaking down the Full Spectrum Frequency range
// ===============================================
// We consider breaking down a full spectrum frequency range into 8 bands as follows:
// * Low Frequencies (20 Hz - 250 Hz): Bass sounds, foundational in music genres like electronic and hip-hop.
// Within this we consider two ranges - the Sub-bass range & the Bass range as follows:
//      ** Sub-bass (20-60 Hz):
//      Higher gains to emphasize deep bass, which adds warmth and fullness, particularly effective indoors and in cars.
//      This range provides the deep thump felt in music, often used in genres like hip-hop and electronic music.
//      ** Bass (60-250 Hz):
//      This range adds fullness to sound. A substantial boost here enhances the presence of kick drums and bass guitars.
//      It's important to balance the bass without causing muddiness.
// * Mid Frequencies (250 Hz - 4 kHz): Contains most vocal sounds and many instruments, crucial for clarity in speech and music.
// Within this we consider three ranges, cumulatively called the Vocal range - The Low-mid range, Mid range and High-Mid range as follows:
//      ** Low Mid Frequencies (250-1000 Hz):
//      The range is crucial for warmth and clarity in vocals and instruments.
//      It is essential to avoid excessive boosts that can create resonance or harshness.
//      Moderate boosts ensure fullness in the sound, enhances lower vocal resonance and instrument richness without overwhelming
//      the overall mix.
//      ** Mid Frequencies (1000-2000 Hz):
//      This range is also critical for vocal clarity and instrument articulation, forming the core of many audio elements.
//      A balanced boost ensures that speech and melodies can be easily understood
//      It is also crucial for clarity & so its essential to avoid excessive boosts.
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

// Key Components of Vocal and Instrumental Frequencies
// ====================================================
// INSTRUMENT/ELEMENT   FUNDAMENTAL FREQUENCY RANGE (HZ)        RELEVANT MIDRANGE BAND
// Vocals               85 - 255 (male), 165 - 255 (female)     LowMid and Mid
// Piano                27.5 - 4186 (across octaves)            LowMid to HighMid
// Guitar               82 - 1200 (across octaves)              Mid and HighMid
// Strings              196 - 4000                              LowMid to HighMid

// Harmonic Structure in Instruments
// =================================
// Vocals:
//      The harmonics of the human voice contribute to its unique timbre. Depending on the singer and the technique,
//      the higher frequencies created by harmonics can enhance the expressiveness of the performance.
// Piano:
//      The harmonics in piano sound contribute significantly to its character. When played, each note generates
//      a complex harmonic spectrum that fills the frequency range, especially the higher frequencies, allowing for a rich sound.
// Strings and Other Instruments:
//      Instruments like violins and guitars also create intricate harmonic structures.
//      These harmonics can enhance both depth and brilliance, particularly in the extreme high-frequency ranges.

// How to handle boosting of the midrange frequencies:
// ==================================================
// Boosting the midrange, which corresponds to the fundamental frequencies, can enhance the core qualities of vocals and instruments.
// However, careful consideration is needed when deciding how much to boost the harmonics also present in the higher frequencies.
// Here are some guidelines:
// ## Guidelines for Boosting Midrange and Harmonics
// ### Understanding the Relationship
// 1. **Complementary Boosting**: When you boost the midrange:
//      - It’s often beneficial to **adjust the higher frequencies (harmonics)** in a complementary manner.
//        This helps maintain balance and prevents the mix from sounding overly thick or dull.
// 2. **Avoiding Frequency Masking**: Boosting the midrange can sometimes mask the clarity of the higher harmonics,
//    making it necessary to address those higher frequencies appropriately.
//
// ### Recommended Boosting Techniques
//
// | **Action**                    | **Description**                                                 | **Recommended Frequency Range** |
// |-------------------------------|-----------------------------------------------------------------|---------------------------------|
// | **Midrange Boost**            | Enhance core frequencies for warmth and clarity.                | **250 Hz - 2 kHz**              |
// | **Harmonic Presence Boost**   | Subtly enhance the presence of harmonics for clarity.           | **3 kHz - 5 kHz**               |
// | **Brilliance Boost**          | Add airiness and brightness while maintaining balance.           | **8 kHz - 12 kHz**             |
// |-------------------------------|-----------------------------------------------------------------|---------------------------------|
//
//
// ### Specific Boosting Recommendations
//
// 1. **Midrange Boosting**:
//    - **Amount**: A boost of **2 to 4 dB** is often sufficient to enhance warmth without overwhelming the mix.
//
// 2. **Harmonic Presence Boost**:
//   - After boosting the midrange, consider a gentle boost in the **3 kHz - 5 kHz** range.
//     A boost of **1 to 3 dB** here can enhance clarity and ensure that higher harmonics remain prominent.
//
// 3. **Brilliance Boost**:
//   - If required, follow up with a subtle boost in the treble frequencies (**8 kHz - 12 kHz**) to add sparkle,
//     typically in the range of **1 to 3 dB**. Be cautious, as too much can lead to a harsh sound.
//

let NUM_EQ_BANDS = 8
let SUB_BASS = "sub-bass`"
let BASS = "bass"
let LOW_MID = "low-mid"
let MID = "mid"
let HIGH_MID = "high-mid"
let PRESENCE = "presence"
let BRILLIANCE = "brilliance"
let AIR = "air"

@available(iOS 15.0, *)
public func getAVAudioUnitEQ () -> AVAudioUnitEQ {
    let eqUnit = AVAudioUnitEQ (numberOfBands: NUM_EQ_BANDS)
    
    let frequencies = getEQBandFrequencies ()
    let qValues = getEQBandQValues ()
    
    guard frequencies.count == eqUnit.bands.count else {
        AppLog.error ("error in eqband count")
        return eqUnit
    }
    guard qValues.count == eqUnit.bands.count else {
        AppLog.error ("error in eqband count")
        return eqUnit
    }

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
        band.bandwidth = qValues[i]
        band.bypass = false

       band.gain = 0
    }
    
    return eqUnit
}

// Return an array of 8 floats representing Sub-bass, Bass, Low-mid, Mid, High-mid, Presence, Brilliance & Air bands of an EQ Unit
private func getEQBandFrequencies () -> [Float] {
    
    // Return the bands frequencies at the geometric mean of its lower and upper frequency values.
    // We use geometric mean, since the frequency value increases multiplicatively.
    return [
        sqrtf (20.0 + 60.0),        // Sub-bass
        sqrtf (60.0 + 250.0),       // Bass
        sqrtf (250.0 + 1000.0),     // Low-mid
        sqrtf (1000.0 + 2000.0),    // Mid
        sqrtf (2000.0 + 4000.0),    // High-mid
        sqrtf (4000.0 + 6000.0),    // Presence
        sqrtf (6000.0 + 12000.0),   // Brilliance
        sqrtf (12000.0 + 20000.0)   // Air
        ]
}

private func getEQBandQValues () -> [Float] {
    // Return the Q Values - based on the geometric mean value above. A Q Value is applied to the band's width.
    // Q is defined as:
    //  Q = f_c / (f_2 - f_1)
    //      Where: f_c = center frequency, f_1 & f_2 are the two edges of the range
    return [
    0.7,    // Sub-bass
    0.9,    // Bass
    1.0,    // Low-mid
    1.1,    // Mid
    1.1,    // High-mid
    1.0,    // Presence
    0.9,    // Brilliance
    0.8     // Air
    ]
    
}

// EQGains is used to store a set of gains for given eq-bands in Decibels

public struct EQGains {
    var subBass: Float
    var bass: Float
    var lowMid: Float
    var mid: Float
    var highMid: Float
    var presence: Float
    var brilliance: Float
    var air: Float
    
    public init (subBass: Float = 0.0 , bass: Float = 0.0, lowMid: Float = 0.0, mid: Float = 0.0, highMid: Float = 0.0, presence: Float = 0.0, brilliance: Float = 0.0, air: Float = 0.0) {
        self.subBass = subBass
        self.bass = bass
        self.lowMid = lowMid
        self.mid = mid
        self.highMid = highMid
        self.presence = presence
        self.brilliance = brilliance
        self.air = air
    }
    
    public mutating func combine (eqGains: EQGains) {
        self.subBass = self.subBass + eqGains.subBass
        self.bass = self.bass + eqGains.bass
        self.lowMid = self.lowMid + eqGains.lowMid
        self.mid = self.mid + eqGains.mid
        self.highMid = self.highMid + eqGains.highMid
        self.presence = self.presence + eqGains.presence
        self.brilliance = self.brilliance + eqGains.brilliance
        self.air = self.air + eqGains.air
    }
    
    // Boost 'self' by given boostFactor.
    public mutating func boostOld (boostFactor: Float) {
        self.subBass = boostGain (self.subBass, boostFactor: boostFactor)
        self.bass = boostGain (self.bass, boostFactor: boostFactor)
        self.lowMid = boostGain (self.lowMid, boostFactor: boostFactor)
        self.mid = boostGain (self.mid, boostFactor: boostFactor)
        self.highMid = boostGain (self.highMid, boostFactor: boostFactor)
        self.presence = boostGain (self.presence, boostFactor: boostFactor)
        self.brilliance = boostGain (self.brilliance, boostFactor: boostFactor)
        self.air = boostGain (self.air, boostFactor: boostFactor)
    }
    
    public mutating func boostOld (eqBoosts: EQBoosts) {
        self.subBass = boostGain (self.subBass, boostFactor: eqBoosts.bass)
        self.bass = boostGain (self.bass, boostFactor: eqBoosts.bass)
        
        self.lowMid = boostGain (self.lowMid, boostFactor: eqBoosts.vocal)
        self.mid = boostGain (self.mid, boostFactor: eqBoosts.vocal)
        self.highMid = boostGain (self.highMid, boostFactor: eqBoosts.vocal)
        
        self.presence = boostGain (self.presence, boostFactor: eqBoosts.treble)
        self.brilliance = boostGain (self.brilliance, boostFactor: eqBoosts.treble)
        self.air = boostGain (self.air, boostFactor: eqBoosts.treble)
    }

    // Compute and store in 'self' eqGain values given speakerType, audioLocation and other factors
    public mutating func computeOld (speakerType: SpeakerType, audioLocation: AudioLocation, boostFactor: Float) {
        if audioLocation == .Default { return }
        
        self = audioLocation.getEQGains ()
        let speakerEQGains = speakerType.getEQGains ()
        self.combine (eqGains: speakerEQGains)
        
        self.boostOld (boostFactor: boostFactor)
    }
    
    public mutating func compute (speakerType: SpeakerType, audioLocation: AudioLocation, eqBoosts: EQBoosts) {
        if audioLocation == .Default { return }
        
        self = audioLocation.getEQGains()
        let speakerEQGains = speakerType.getEQGains()
        self.combine(eqGains: speakerEQGains)
        
        self.applyEQBoosts(eqBoosts: eqBoosts)
    }
    
    public mutating func applyEQBoosts (eqBoosts: EQBoosts) {
        
        // Each EQ band receives influence from all three controls, but with different strengths depending on its frequency.
        // The final gain becomes:
        // G_final = G_environment + (W_b * B + W_m * M + W_t * T)
        // Where:
        // G_environment = gain from location/speaker matrix
        // B = EQBoosts.bass
        // M = EQBoosts.vocal/mid
        // T = EQBoosts.treble
        
        // Wb, Wm, Wt = weights for that band
        
        struct EQWeights {
            let bass: Float
            let vocal: Float
            let treble: Float
        }

        let weights: [EQWeights] = [
            .init (bass:1.0, vocal:0.0, treble:0.0),
            .init (bass:0.8, vocal:0.2, treble:0.0),
            .init (bass:0.3, vocal:0.7, treble:0.0),
            .init (bass:0.1, vocal:1.0, treble:0.0),
            .init (bass:0.0, vocal:1.2, treble:0.2),
            .init (bass:0.0, vocal:0.5, treble:0.5),
            .init (bass:0.0, vocal:0.2, treble:0.8),
            .init (bass:0.0, vocal:0.0, treble:1.0)
        ]

        let bassBoost = eqBoosts.bass * 6
        let vocalBoost = eqBoosts.vocal * 6
        let trebleBoost = eqBoosts.treble * 6

        self.subBass += weights[0].bass * bassBoost + weights[0].vocal * vocalBoost + weights[0].treble * trebleBoost
        self.bass += weights[1].bass * bassBoost + weights[1].vocal * vocalBoost + weights[1].treble * trebleBoost
        self.lowMid += weights[2].bass * bassBoost + weights[2].vocal * vocalBoost + weights[2].treble * trebleBoost
        self.mid += weights[3].bass * bassBoost + weights[3].vocal * vocalBoost + weights[3].treble * trebleBoost
        self.highMid += weights[4].bass * bassBoost + weights[4].vocal * vocalBoost + weights[4].treble * trebleBoost
        self.presence += weights[5].bass * bassBoost + weights[5].vocal * vocalBoost + weights[5].treble * trebleBoost
        self.brilliance += weights[6].bass * bassBoost + weights[6].vocal * vocalBoost + weights[6].treble * trebleBoost
        self.air += weights[7].bass * bassBoost + weights[7].vocal * vocalBoost + weights[7].treble * trebleBoost
    }
} // EQGains

/**
 Boost EQ gains separately for bass, vocal, and treble frequency ranges.
 
 - Parameters:
    - bassBoost: Boost factor for bass frequencies (subBass and bass bands).
    - vocalBoost: Boost factor for vocal frequencies (lowMid, mid, and highMid bands).
    - trebleBoost: Boost factor for treble frequencies (presence, brilliance, and air bands).
 
 Each boost factor is a multiplier where values greater than 1.0 will increase the gain, and values between 0 and 1.0 will attenuate the gain.
 */
public struct EQBoosts {
    public var bass: Float
    public var vocal: Float
    public var treble: Float
    
    public init (bass: Float = 1.0, vocal: Float = 1.0, treble: Float = 1.0) {
        self.bass = bass
        self.vocal = vocal
        self.treble = treble
    }
}


/*
// This is based on an older iteraton
func adjustEQGainsOld (speakerType: SpeakerType, audioLocation: AudioLocation, groupListening: Bool, boostFactor: Float) -> [String: Float] {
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
*/

let DELTA_FLOAT: Float = 0.000001

// It is important to note that Decibels is a logarithmic scale.
private func boostGain (_ originalGain: Float?, boostFactor: Float) -> Float {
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
