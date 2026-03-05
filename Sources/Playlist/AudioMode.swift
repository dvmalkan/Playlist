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
    case IndoorNight = "IndoorNight"
    case Outdoor = "Outdoor"
    case Car = "Car"

    // Get EQ Gains to be applied to an EQ Unit with 5 Bands
    public func getEQGains () -> [Float] {
        
        switch self {
            
        case .Original:
            return [0, 0, 0, 0, 0]
            
        case .Indoor:
            // Slight Warmth, Neutral, Neutral, Neutral, Slight Brightness]
            return [1, 0, 0, 0, 1.2]
            
        case .IndoorNight:
            // Warmth, Sligth Softening, Soften Presence, Reduce Harshness, Soften Highs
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
            // 20% to 30% for warmth and richness.
            preset = .mediumRoom
            wetDryMix = 25
            
        case .IndoorNight:
            // 10% to 20% for a calming experience.
            preset = .mediumRoom
            wetDryMix = 15
            
        case .Outdoor:
            // 5% to 15% to maintain clarity against ambient noise.
            preset = .largeHall
            wetDryMix = 20
            
        case .Car:
            // 15% to 25% to enhance fullness while preserving intelligibility.
            preset = .smallRoom
            wetDryMix = 20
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
            // A delay can create a sense of space without overwhelming the direct sound, suitable for music or dialogue.
            // a shorter delay of 50 to 100 ms helps maintain a sense of closeness and clarity.
            // Wet/Dry Mix: 20% to 30%
            // Delay Time: 50 ms to 100 ms
            wetDryMix = 25
            delayTime = 0.075
            
        case .IndoorNight:
            // A shorter delay time adds subtle enhancement without creating an echo effect, promoting a relaxing atmosphere.
            // Slightly longer delays (80 to 160 ms) create a cozy ambiance without being overly echoing.
            // Wet/Dry Mix: 10% to 20%
            // Delay Time: 80 ms to 160 ms
            wetDryMix = 15
            delayTime = 0.12

        case .Outdoor:
            // Slightly longer delays (100 to 200 ms) help simulate natural reverb caused by large spaces.
            // Wet/Dry Mix: 5% to 15%
            // Delay Time: 100 ms to 200 ms
            wetDryMix = 10
            delayTime = 0.15
            
        case .Car:
            // Shorter delays (30 to 70 ms) are preferable to avoid causing confusion with car noises
            // Thedelay adds a sense of depth without blurring the sound, enhancing the listening experience in a vehicle.
            // Wet/Dry Mix: 15% to 25%
            // Delay Time: 30 ms to 70 ms
            wetDryMix = 20
            delayTime = 0.05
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
