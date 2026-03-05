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
    
    // When can AVAudioSession report multiple outputs?
    // ================================================
    // (As per ChatGPT)
    // AVAudioSession.currentRoute.outputs can, in some situations, contain more than one AVAudioSessionPortDescription.
    // While many common routes have a single output, iOS and iPadOS can report multiple outputs during transitions or
    // composite routes. Here are the primary conditions:
    // * AirPlay with local mirroring fallback
    // When streaming via AirPlay, the system may maintain a local output as a fallback during setup/teardown,
    // briefly resulting in multiple outputs (e.g., .airPlay plus a built-in output).
    // On some setups, AirPlay to an Apple TV while the device still plays system sounds locally can transiently
    // report more than one output during route changes.
    // * Route transitions and handoffs
    // While switching outputs (e.g., unplugging headphones, moving from Bluetooth to built-in,
    // accepting a car Bluetooth connection), the route can temporarily include both the old and new outputs during
    // the transition window.
    // Handoff-like behavior between Bluetooth profiles (A2DP vs. HFP) can also cause transient multi-output states.
    // * Bluetooth multipoint and profile overlap
    // Certain Bluetooth devices support multiple profiles or multipoint connections.
    // While the system settles on the active audio route, you may briefly see both a Bluetooth output and
    // a built-in/other output reported.
    // * CarPlay / External accessories
    // When connecting to car audio or certain external accessories, the system may momentarily report both
    // the accessory route and a local route during negotiation.
    // * System-managed composite routes
    // In rare cases, the system creates composite routes for specific categories/modes
    // (e.g., voice processing or telephony contexts) where output can be conceptually split
    // (e.g., call audio to receiver while other audio routes exist).
    // Most third-party apps won’t see stable multi-output routes in normal playback, but
    // transitional multi-output states can occur.
    // * Simulator and edge cases
    // The iOS Simulator or atypical device states can sometimes produce unexpected route descriptions that
    // include more than one output, especially during testing or when changing audio settings rapidly.
    // * Why prioritization helps
    // Because these multi-output scenarios are often transitional or composite, prioritizing by semantics
    // (AirPlay > Car > Bluetooth > Headphones/Wired > Built-in) ensures you select the most user-meaningful output
    // for your app’s behavior. Even if multiple outputs are reported, choosing the one that best represents
    // the user’s intended device (e.g., AirPlay or Car) improves consistency.
    
    public static func detect () -> AudioOutput {
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs

        // If there are multiple outputs (see discussion above), pick the most specific by priority.
        // Priority: AirPlay > Car > Bluetooth > Headphones/Wired > Built-in
        var candidate: AudioOutput?

        for output in outputs {
            switch output.portType {
            case .airPlay:
                return .AirPlayExternal

            case .carAudio:
                // Highest priority after AirPlay
                candidate = candidate ?? .CarSpeaker

            case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
                if candidate != .CarSpeaker {
                    candidate = .BluetoothSpeaker
                }

            case .headphones, .headsetMic:
                if candidate != .CarSpeaker && candidate != .BluetoothSpeaker {
                    candidate = .Headphone
                }

            case .builtInSpeaker:
                if candidate == nil {
                    let idiom = UIDevice.current.userInterfaceIdiom
                    candidate = (idiom == .phone) ? .PhoneSpeaker : .BuiltInSpeaker
                }

            case .builtInReceiver:
                if candidate == nil {
                    candidate = .PhoneSpeaker
                }

                /* TBD .. for later
            case .lineOut, .hdmi, .displayPort, .avb, .fireWire, .usbAudio:
                if candidate == nil {
                    candidate = .BuiltInSpeaker
                }
                 */

            default:
                continue
            }
        }

        if let candidate {
            return candidate
        }

        // No outputs reported; fallback by device type
        let idiom = UIDevice.current.userInterfaceIdiom
        return (idiom == .phone) ? .PhoneSpeaker : .BuiltInSpeaker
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

