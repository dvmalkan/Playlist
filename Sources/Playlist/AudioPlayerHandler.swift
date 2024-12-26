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
public class AudioPlayerHandler: NSObject, AVAudioPlayerDelegate {
    var audioPlayable: FileURLPlayableItem

    public init (audioPlayable: FileURLPlayableItem) {
        self.audioPlayable = audioPlayable
        super.init ()
        
        audioPlayable.registerHandler (audioPlayerHandler: self)
    }

    public func audioPlayerDidFinishPlaying (_ player: AVAudioPlayer, successfully flag: Bool) {
        print ("In audioPlayerDidFinishPlaying")
        NotificationCenter.default.post (name: .finishedPlaying, object: nil)
    }
}

extension Notification.Name {
    static let finishedPlaying = Notification.Name ("finishedPlaying")
}
