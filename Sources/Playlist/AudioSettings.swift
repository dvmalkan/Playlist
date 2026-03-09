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

    init (audioLocation: AudioLocation, speakerType: SpeakerType, eqBoosts: EQBoosts) {
        self.audioLocation = audioLocation
        self.speakerType = speakerType
        self.eqBoosts = eqBoosts
    }
}
