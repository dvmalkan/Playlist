//
//  AudioPlayerHandler.swift
//  my-music-app
//
//  Created by Deepak Malkan on 9/4/24.
//

import Foundation
import SwiftUI
import AVFoundation

/// The AudioPlayerHandler's only job is to detect when an AVAudioPlayer finishes playing. We need to know this, to start playing the next music item.
@available(macOS 10.15, *)
@available(iOS 15, *)
class AudioPlayerHandler: NSObject, AVAudioPlayerDelegate {
    var audioPlayable: Playable

    init (audioPlayable: Playable) {
        self.audioPlayable = audioPlayable
        super.init ()
        
        audioPlayable.registerHandler (audioPlayerHandler: self)
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        print ("In audioPlayerDidFinishPlaying")
        audioPlayable.finishedPlaying = true
    }
}
