//
//  PlayContext.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/22/26.
//


#if os(iOS)

@available(iOS 16.0, *)
public struct PlayContext {
    public let audioEngineManager: AVAudioEngineManager

    public init (audioEngineManager: AVAudioEngineManager)
    {
        self.audioEngineManager = audioEngineManager
    }
}
#elseif os(macOS)

@available(macOS 13.0, *)
public struct PlayContext {
    
    public init () { }
}
#endif
