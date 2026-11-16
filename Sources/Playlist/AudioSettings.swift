//
//  AudioSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

public class AudioSettings {
    public var audioLocation: AudioLocation
    public var speakerType: SpeakerType
    public var eqBoosts: EQBoosts
    public var vocalReductionFactor: Float  // From 1.0 to 0.0
    public var pitchAdjustmentFactor: Float // In Cents. 100 cents = 1 semitone, 1200 cents = 1 octave. 0 = original pitch
    public var speedAdjustmentFactor: Float // 1.0 = original speed. 0.5 = half speed. 2.0 = double speed

    init (audioLocation: AudioLocation, speakerType: SpeakerType, eqBoosts: EQBoosts, vocalReductionFactor: Float, pitchAdjustmentFactor: Float, speedAdjustmentFactor: Float) {
        self.audioLocation = audioLocation
        self.speakerType = speakerType
        self.eqBoosts = eqBoosts
        self.vocalReductionFactor = vocalReductionFactor
        self.pitchAdjustmentFactor = pitchAdjustmentFactor
        self.speedAdjustmentFactor = speedAdjustmentFactor
    }
}
