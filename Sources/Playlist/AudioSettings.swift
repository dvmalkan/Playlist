//
//  AudioSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

public class AudioSettings {
    public var audioLocation: AudioLocation
    public var speakerType: SpeakerType
    public var audioBoostScale: Float

    init (audioLocation: AudioLocation, speakerType: SpeakerType, boostScale: Float) {
        self.audioLocation = audioLocation
        self.speakerType = speakerType
        self.audioBoostScale = boostScale
    }
}
