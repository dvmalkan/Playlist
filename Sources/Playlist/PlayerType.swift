//
//  PlayerContext.swift
//  Playlist
//
//  Created by Deepak Malkan on 1/1/25.
//

import AVFoundation
import MediaPlayer

public enum PlayerType {
    case AVAudioPlayer
    case AVPlayer
    case MediaPlayer
    case Unknown
}

extension Notification.Name {
    static let AVAudioPlayer = Notification.Name ("AVAudioPlayer")
    static let AVPlayer = Notification.Name ("AVPlayer")
    static let MediaPlayer = Notification.Name ("MediaPlayer")
}
