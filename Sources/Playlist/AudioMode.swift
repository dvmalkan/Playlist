//
//  AudioMode.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

import Foundation

public enum AudioMode: String, CaseIterable, Identifiable {
    
    public var id: String { self.rawValue }
    
    case Studio = "Studio"
    case Room = "Room"
    case Live = "Live"
    case Midnight = "Midnight"
    case Car = "Car"
}

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class AudioModeModel : Equatable, ObservableObject {
    public private(set) var audioModeList: [AudioMode]
    public private(set) var currentAudioMode: AudioMode
    
    init (audioModeList: [AudioMode], currentAudioMode: AudioMode) {
        self.audioModeList = audioModeList
        self.currentAudioMode = currentAudioMode
    }
    
    private func setCurrentFrom (audioMode: AudioMode, propagateChange: Bool = false) {
        if self.currentAudioMode == audioMode { return }
        self.currentAudioMode = audioMode
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .audioModeChange, object: audioMode)
        }
    }
    
    // This function is internal by design. Use the PlaylistSettings to set current AudioMode for public access.
    func setCurrentFrom (rawValue: String, propagateChange: Bool = false) throws {
        for audioMode in self.audioModeList {
            if audioMode.rawValue != rawValue { continue }
            
            setCurrentFrom (audioMode: audioMode, propagateChange: propagateChange)
            return
        }
        throw ErrorAudioModeModel.CannotSetCurrentAudioMode ("Could not set currentAudioMode from \(rawValue)")
    }
    
    // Return the list of stored AudioMode's and the current AudioMode
    public static func load () -> AudioModeModel {
        let audioModeList = AudioMode.allCases
        let currentAudioMode = audioModeList[0]
        
        let audioModeModel = AudioModeModel (audioModeList: audioModeList, currentAudioMode: currentAudioMode)
        return audioModeModel
    }
    
    // Conform to Equatable
    public static func == (lhs: AudioModeModel, rhs: AudioModeModel) -> Bool {
        return lhs.currentAudioMode == rhs.currentAudioMode
    }
}
public extension Notification.Name {
    static let audioModeChange = Notification.Name ("audioModeChange")
}
