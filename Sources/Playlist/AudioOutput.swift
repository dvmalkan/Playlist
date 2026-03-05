//
//  AudioOutput.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/27/26.
//
import AVFoundation
import UIKit
import MyUtilLib

public enum AudioOutput: String, CaseIterable, Identifiable {
    
    public var id: String { self.rawValue }
    
    case PhoneSpeaker = "PhoneSpeaker"          // iPhone
    case BuiltInSpeaker = "BuiltInSpeaker"      // MacBook / iPad Pro
    case Headphone = "Headphone"
    case BluetoothSpeaker = "BluetoothSpeaker"
    case CarSpeaker = "CarSpeaker"
    case AirPlayExternal = "AirPlayExternal"
    
    public static func detect () -> AudioOutput {
        
        let session = AVAudioSession.sharedInstance ()
        guard let output = session.currentRoute.outputs.first else {
            return .PhoneSpeaker
        }
        
        switch output.portType {
            
        case .builtInSpeaker:
            
            let idiom = UIDevice.current.userInterfaceIdiom
            
            if idiom == .phone {
                return .PhoneSpeaker
            } else {
                return .BuiltInSpeaker
            }
            
        case .headphones:
            return .Headphone
            
        case .bluetoothA2DP, .bluetoothLE:
            return .BluetoothSpeaker
            
        case .carAudio:
            return .CarSpeaker
            
        case .airPlay:
            return .AirPlayExternal
            
        default:
            return .BuiltInSpeaker
        }
    }
    
    // Components of Full Spectrum:
    // Low Frequencies (20 Hz - 250 Hz): Bass sounds, foundational in music genres like electronic and hip-hop.
    // Mid Frequencies (250 Hz - 4 kHz): Contains most vocal sounds and many instruments, crucial for clarity in speech and music.
    // High Frequencies (4 kHz - 20 kHz): Adds brightness and detail, enhancing experiences in music and film.
    // We use five bands as follows:
    // (a) One low frequency band for bass.
    // (b) Three mid-range frequency bands - LowMid, Mid, and HighMid
    // (c) One high frequency band for treble
    // Return an array of 5 floats representing Low, MidLow, Mid, MidHigh, High bands of an EQ Unit
    public func getEQFrequencies () -> [Float] {
        
        switch self {
            
        case .PhoneSpeaker:
            // Shortest frequency range
            return [150, 400, 1200, 3500, 7500]
        case .BuiltInSpeaker:
            // Somewhat short frequency range
            return [100, 300, 1000, 3200, 9000]
            
        case .Headphone:
            // Full spectrum
            return [60, 250, 1000, 3000, 12000]
            
        case .BluetoothSpeaker:
            // Often has mid-bass boosted
            return [90, 280, 1000, 3200, 9500]
            
        case .CarSpeaker:
            // Strong low end, with cabin resonances at about ~120Hz
            return [80, 250, 1000, 3500, 10000]
            
        case .AirPlayExternal:
            // Consider as a full range system
            return [60, 300, 1000, 3500, 14000]
        }
    }

    // Get EQ Gain Offsets to be applied to an EQ Unit with 5 Bands.
    // These offsets are added to the EQ Gains derived from AudioMode.
    func getEQGainOffsets () -> [Float] {
        switch self {
            
        case .PhoneSpeaker:
            return [3.0, -2.0, 1.5, 3.0, 2.2]
            
        case .BuiltInSpeaker:
            return [0.5, -0.5, 0, 0.5, 0.5]
            
        case .Headphone:
            return [0, 0, 0, 0, 0]
            
        case .BluetoothSpeaker:
            return [1.0, -0.5, 0.5, 1.0, 0.5]
            
        case .CarSpeaker:
            return [1.5, -1.5, 1.0, 1.5, 1.0]
            
        case .AirPlayExternal:
            return [0, 0, 0, 0.5, 0.5]
        }
    }
    
    public func getReverbUnitScale () -> Float {
        
        switch self {
        case .PhoneSpeaker:
            return 1.1
        case .CarSpeaker:
            return 0.5
        case .Headphone:
            return 1.1
        default:
            return 1.0
        }
    }
    
    public func getDelayUnitScale () -> Float {
        switch self {
        case .PhoneSpeaker:
            return 1.1
        case .CarSpeaker:
            return 0.3
        case .Headphone:
            return 1.0
        default:
            return 1.0
        }
    }
} // AudioOutput

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class AudioOutputModel : Equatable, ObservableObject {
    public private(set) var audioOutputList: [AudioOutput]
    public private(set) var currentAudioOutput: AudioOutput
    
    init (audioOutputList: [AudioOutput], currentAudioOutput: AudioOutput) {
        self.audioOutputList = audioOutputList
        self.currentAudioOutput = currentAudioOutput
    }
    
    private func setCurrentFrom (audioOutput: AudioOutput, propagateChange: Bool = false) {
        if self.currentAudioOutput == audioOutput { return }
        self.currentAudioOutput = audioOutput
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .audioOutputChange, object: audioOutput)
        }
    }
    
    // This function is internal by design. Use the PlaylistSettings to set current AudioOutput for public access.
    func setCurrentFrom (rawValue: String, propagateChange: Bool = false) throws {
        for audioOutput in self.audioOutputList {
            if audioOutput.rawValue != rawValue { continue }
            
            setCurrentFrom (audioOutput: audioOutput, propagateChange: propagateChange)
            return
        }
        
        // If rawValue cannot be matched then default to .BuiltInSpeaker
        setCurrentFrom (audioOutput: .BuiltInSpeaker, propagateChange: propagateChange)
    }
    
    // Return the list of stored AudioOutput's and the current AudioOutput
    public static func load () -> AudioOutputModel {
        let audioOutputList = AudioOutput.allCases
        let currentAudioOutput = audioOutputList[0]
        
        let audioOutputModel = AudioOutputModel (audioOutputList: audioOutputList, currentAudioOutput: currentAudioOutput)
        return audioOutputModel
    }
    
    // Conform to Equatable
    public static func == (lhs: AudioOutputModel, rhs: AudioOutputModel) -> Bool {
        return lhs.currentAudioOutput == rhs.currentAudioOutput
    }
} // AudioOutputMdel

public extension Notification.Name {
    static let audioOutputChange = Notification.Name ("audioOutputChange")
}

