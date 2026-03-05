//
//  AudioSettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

public class AudioSettings {
    public var audioMode: AudioMode
    public var audioOutput: AudioOutput
    public var groupListening: Bool
    public var audioBoostScale: Float

    init (audioMode: AudioMode, audioOutput: AudioOutput, groupListening: Bool, boostScale: Float) {
        self.audioMode = audioMode
        self.audioOutput = audioOutput
        self.groupListening = groupListening
        self.audioBoostScale = boostScale
    }
}
