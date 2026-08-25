//
//  AVAudioHandler.swift
//  Playlist
//
//  Created by Deepak Malkan on 8/25/26.
//

import Foundation

// A protocol that allows to switch between AVAudioPlayerManager and AVAudioFileManager. This is used by
// FileURLPlayableItem and provides the ability to use FileURLPlayableItem in both iOS and MacOS.
// MacOS does not support AVAudioFile + AVAudioEngine - which is available only on iOS.
@available(iOS 16.0, *)
@available(macOS 13.0, *)
protocol AVFileURLAudio {
    func prepareToPlay (playContext: PlayContext) throws
    func play (playContext: PlayContext, audioSettings: AudioSettings?)
    func playAt (playContext: PlayContext, atTime: Double, audioSettings: AudioSettings?)
    func isPlaying (playContext: PlayContext) -> Bool
    func pause (playContext: PlayContext, userInitiated: Bool)
    func stop (playContext: PlayContext)
    func getCurrentTime (playContext: PlayContext) -> TimeInterval
}
