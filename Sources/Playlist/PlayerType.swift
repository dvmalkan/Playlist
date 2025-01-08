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

public extension Notification.Name {
    static let avAudioPlayer = Notification.Name ("avAudioPlayer")
    static let avPlayer = Notification.Name ("avPlayer")
    static let mediaPlayer = Notification.Name ("mediaPlayer")
}
