//
//  AudioLocation.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/25/26.
//

import Foundation
import AVFoundation

public enum AudioLocation: String, CaseIterable, Identifiable {
    
    public var id: String { self.rawValue }
    
    case Default = "Default"
    case Indoor = "Indoor"
    case IndoorNight = "IndoorNight"
    case Outdoor = "Outdoor"
    case Car = "Car"
    case Plane = "Plane"

    public func getReverbUnitFactors () -> (preset: AVAudioUnitReverbPreset, wetDryMix: Float) {
        
        var preset: AVAudioUnitReverbPreset
        var wetDryMix: Float = 0
        
        // open func loadFactoryPreset(_ preset: AVAudioUnitReverbPreset)
        
        switch self {
            
        case .Default:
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
            
        case .Plane:
            // 15% to 25% to enhance fullness while preserving intelligibility.
            preset = .largeHall
            wetDryMix = 20
        }
        
        return (preset: preset, wetDryMix: wetDryMix)
    }
    
    public func getDelayUnitFactors () -> (wetDryMix: Float, delayTime: Float?) {
        var wetDryMix: Float = 0
        var delayTime: Float? = nil
        
        switch self {
            
        case .Default:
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
            
        case .Plane:
            // Shorter delays (30 to 70 ms) are preferable to avoid causing confusion with plane noises
            // Thedelay adds a sense of depth without blurring the sound, enhancing the listening experience in a vehicle.
            // Wet/Dry Mix: 15% to 25%
            // Delay Time: 30 ms to 70 ms
            wetDryMix = 20
            delayTime = 0.05
        }
        
        return (wetDryMix: wetDryMix, delayTime: delayTime)
    }
        
} // AudioLocation

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class AudioLocationModel : Equatable, ObservableObject {
    public private(set) var audioLocationList: [AudioLocation]
    public private(set) var currentAudioLocation: AudioLocation
    
    init (audioLocationList: [AudioLocation], currentAudioLocation: AudioLocation) {
        self.audioLocationList = audioLocationList
        self.currentAudioLocation = currentAudioLocation
    }
    
    private func setCurrentFrom (audioLocation: AudioLocation, propagateChange: Bool = false) {
        if self.currentAudioLocation == audioLocation { return }
        self.currentAudioLocation = audioLocation
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .audioLocationChange, object: audioLocation)
        }
    }
    
    // This function is internal by design. Use the PlaylistSettings to set current AudioLocation for public access.
    func setCurrentFrom (rawValue: String, propagateChange: Bool = false) throws {
        for audioLocation in self.audioLocationList {
            if audioLocation.rawValue != rawValue { continue }
            
            setCurrentFrom (audioLocation: audioLocation, propagateChange: propagateChange)
            return
        }
        // If rawValue cannot be matched, then default to .Original
        setCurrentFrom (audioLocation: .Default, propagateChange: propagateChange)
    }
    
    // Return the list of stored AudioLocation's and the current AudioLocation
    public static func load () -> AudioLocationModel {
        let audioLocationList = AudioLocation.allCases
        let currentAudioLocation = audioLocationList[0]
        
        let audioLocationModel = AudioLocationModel (audioLocationList: audioLocationList, currentAudioLocation: currentAudioLocation)
        return audioLocationModel
    }
    
    // Conform to Equatable
    public static func == (lhs: AudioLocationModel, rhs: AudioLocationModel) -> Bool {
        return lhs.currentAudioLocation == rhs.currentAudioLocation
    }
}
public extension Notification.Name {
    static let audioLocationChange = Notification.Name ("audioLocationChange")
}
