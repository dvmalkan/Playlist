//
//  AudioMode.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

import Foundation
import AVFoundation

public enum AudioMode: String, CaseIterable, Identifiable {
    
    public var id: String { self.rawValue }
    
    case Original = "Original"
    case Indoor = "Indoor"
    case IndoorSoft = "IndoorSoft"
    case Outdoor = "Outdoor"
    case Car = "Car"

    // Get EQ Gains to be applied to an EQ Unit with 5 Bands
    public func getEQGains () -> [Float] {
        
        switch self {
            
        case .Original:
            return [0, 0, 0, 0, 0]
            
        case .Indoor:
            // Sligth Warmth, Neutral, Neutral, Neutral, Slight Brightness]
            return [1, 0, 0, 0, 1.2]
            
        case .IndoorSoft:
            // Warmth, Sligth Softening, Soften Presence, Reduce Harschness, Soften Highs
            return [2, -1, -2.5, -3.5, -3]
            
        case .Outdoor:
            // [Punch Bass, Reduce Mud, Presence, Clarity, Air / Brigthness
            return [3, -1, 1, 1.8, 2.4]
            
        case .Car:
            // [Bass Control, Reduce Mud, Clarity, Presence, Air]
            return [1.5, -2, 1, 1.5, 1]
        }
    }
    
    public func getReverbUnitFactors () -> (preset: AVAudioUnitReverbPreset, wetDryMix: Float) {
        
        var preset: AVAudioUnitReverbPreset
        var wetDryMix: Float = 0
        
        // open func loadFactoryPreset(_ preset: AVAudioUnitReverbPreset)
        
        switch self {
            
        case .Original:
            preset = .mediumRoom
            wetDryMix = 0
            
        case .Indoor:
            preset = .mediumRoom
            wetDryMix = 18
            
        case .IndoorSoft:
            preset = .mediumRoom
            wetDryMix = 15
            
        case .Outdoor:
            preset = .largeHall
            wetDryMix = 30
            
        case .Car:
            preset = .smallRoom
            wetDryMix = 5
        }
        
        return (preset: preset, wetDryMix: wetDryMix)
    }
    
    public func getDelayUnitFactors () -> (wetDryMix: Float, delayTime: Float?) {
        var wetDryMix: Float = 0
        var delayTime: Float? = nil
        
        switch self {
            
        case .Original:
            wetDryMix = 0
            
        case .Indoor:
            wetDryMix = 10
            delayTime = 0.18
            
        case .IndoorSoft:
            wetDryMix = 0
            
        case .Outdoor:
            wetDryMix = 18
            delayTime = 0.22
            
        case .Car:
            wetDryMix = 0
        }
        
        return (wetDryMix: wetDryMix, delayTime: delayTime)
    }
        
} // AudioMode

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
        // If rawValue cannot be matched, then default to .Original
        setCurrentFrom (audioMode: .Original, propagateChange: propagateChange)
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
