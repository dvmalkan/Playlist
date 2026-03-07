//
//  AudioSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

public class AudioSettings {
    public var audioLocation: AudioLocation
    public var speakerType: SpeakerType
    public var groupListening: Bool
    public var audioBoostScale: Float

    init (audioLocation: AudioLocation, speakerType: SpeakerType, groupListening: Bool, boostScale: Float) {
        self.audioLocation = audioLocation
        self.speakerType = speakerType
        self.groupListening = groupListening
        self.audioBoostScale = boostScale
    }
}
