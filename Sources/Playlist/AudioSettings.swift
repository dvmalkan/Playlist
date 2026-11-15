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
    public var vocalReductionFactor: Float

    init (audioLocation: AudioLocation, speakerType: SpeakerType, eqBoosts: EQBoosts, vocalReductionFactor: Float) {
        self.audioLocation = audioLocation
        self.speakerType = speakerType
        self.eqBoosts = eqBoosts
        self.vocalReductionFactor = vocalReductionFactor
    }
}
