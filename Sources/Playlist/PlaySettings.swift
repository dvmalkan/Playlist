//
//  PlaySettings.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

public class PlaySettings {
    public var audioMode: AudioMode
    public var audioOutput: AudioOutput

    init (audioMode: AudioMode, audioOutput: AudioOutput) {
        self.audioMode = audioMode
        self.audioOutput = audioOutput
    }
}
