//
//  AudioSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

public class AudioSettings {
    public var audioLocation: AudioLocation
    public var audioOutput: AudioOutput
    public var groupListening: Bool
    public var audioBoostScale: Float

    init (audioLocation: AudioLocation, audioOutput: AudioOutput, groupListening: Bool, boostScale: Float) {
        self.audioLocation = audioLocation
        self.audioOutput = audioOutput
        self.groupListening = groupListening
        self.audioBoostScale = boostScale
    }
}
