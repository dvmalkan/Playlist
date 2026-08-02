//
//  SpeakerType.swift
//  Playlist
//
//  Created by Deepak Malkan on 2/27/26.
//
import Foundation
import AVFoundation
#if os(iOS)
import UIKit
#endif
import MyUtilLib

public enum SpeakerType: String, CaseIterable, Identifiable {
    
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
    
#if os(macOS)
    public static func detect () -> SpeakerType {
        return .BuiltInSpeaker
    }
#else
    public static func detect (userInterfaceIdiom: UIUserInterfaceIdiom) -> SpeakerType {
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs

        // If there are multiple outputs (see discussion above), pick the most specific by priority.
        // Priority: AirPlay > Car > Bluetooth > Headphones/Wired > Built-in
        var candidate: SpeakerType?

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
                    // let idiom = UIDevice.current.userInterfaceIdiom
                    candidate = (userInterfaceIdiom == .phone) ? .PhoneSpeaker : .BuiltInSpeaker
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
        // let idiom = UIDevice.current.userInterfaceIdiom
        return (userInterfaceIdiom == .phone) ? .PhoneSpeaker : .BuiltInSpeaker
    }
#endif

    
    // Considerations for Speaker Type
    // ===============================
    // SPEAKER TYPE     [SUB-BASS,BASS]    [LOW-MID, MID, HIGH-MID]     [PRESENCE, BRILLIANCE, AIR]
    // iPhone           [-4 dB, -1 dB]       [ 1 dB, 0 dB, 2 dB]            [3 dB,  2 dB,  1 dB]
    // Built-In         [-2 dB,  0 dB]       [-1 dB, 0 dB, 1 dB]            [2 dB,  1 dB,  1 dB]
    // Headphones       [-1 dB,  0 dB]       [ 0 dB, 0 dB, 0 dB]            [0 dB, -1 dB, -1 dB
    // Bluetooth        [-1 dB,  0 dB]       [-1 dB, 0 dB, 1 dB]            [1 dB,  0 dB,  0 dB]
    // Car Speakers     [-3 dB, -1 dB]       [-2 dB, 0 dB, 1 dB]            [2 dB,  1 dB,  0 dB]
    // AirPlayExternal  [-1 dB,  0 dB]       [-1 dB, 0 dB, 1 dB]            [1 dB,  1 dB,  1 dB]
    
    // Explanation of the values based on the eq band groups:
    // | Band       | Frequency | Perceptual Role            |
    // | ---------- | --------- | -------------------------- |
    // | Sub-bass   | 20 Hz     | Deep bass energy           |
    // | Bass       | 60 Hz     | Punch / weight             |
    // | Low-mid    | 250 Hz    | Warmth / muddiness         |
    // | Mid        | 1000 Hz   | Body of vocals/instruments |
    // | High-mid   | 2000 Hz   | Clarity / articulation     |
    // | Presence   | 4000 Hz   | Vocal intelligibility      |
    // | Brilliance | 6000 Hz   | Detail                     |
    // | Air        | 12000 Hz  | Sparkle / openness         |
    // | ---------- | --------- | -------------------------- |
    // # 1. iPhone Speaker
    // ### Sub-bass −4 dB
    // Phone speakers cannot reproduce frequencies below ~150 Hz.
    // Cutting prevents:
    // * driver distortion
    // * limiter pumping
    // * wasted amplifier power
    // The fundamental bass synthesier will attempt to recreate perceived bass later.
    // ### Bass −1 dB
    // Prevents mid-bass distortion from small drivers attempting to reproduce low frequencies.
    // ### Low-mid +1 dB
    // Small speakers lose warmth because of tiny enclosures.
    // Boost restores instrument body.
    // ### Mid 0 dB
    // 1 kHz is usually already balanced in phone speakers.
    // ### High-mid +2 dB
    // Improves speech intelligibility and instrument articulation.
    // ### Presence +3 dB
    // Critical band for vocal clarity on small speakers.
    // Phones rely heavily on this band to maintain intelligibility.
    // ### Brilliance +2 dB
    // Restores perceived detail lost due to small drivers.
    // ### Air +1 dB
    // Adds openness without introducing hiss or harshness.
    //
    // # 2. Built-In (Laptop / Tablet)
    // These speakers are larger than phones but still limited.
    // ### Sub-bass −2 dB
    // Still prevents unnecessary low-frequency load.
    // ### Bass 0 dB
    // Laptop speakers can handle bass well enough.
    // ### Low-mid −1 dB
    // Laptop enclosures often produce mud around 200–300 Hz.
    // Cut reduces boxiness.
    // ### Mid 0 dB
    // Neutral reference point.
    // ### High-mid +1 dB
    // Improves definition of vocals and instruments.
    // ### Presence +2 dB
    // Enhances speech clarity for movies and video.
    // ### Brilliance +1 dB
    // Adds crispness.
    // ### Air +1 dB
    // Improves perceived openness.
    //
    // # 3. Headphones
    // Headphones are typically closest to flat response, so minimal correction.
    // ### Sub-bass −1 dB
    // Slight reduction prevents excessive rumble common in many consumer headphones.
    // ### Bass 0 dB
    // Headphones already reproduce bass well.
    // ### Low-mid / Mid / High-mid 0 dB
    // These bands are usually balanced in headphone designs.
    // ### Presence 0 dB
    // Neutral.
    // ### Brilliance −1 dB
    // Reduces treble sharpness, which can cause fatigue during long listening.
    // ### Air −1 dB
    // Slight smoothing to avoid hiss emphasis.
    //
    // # 4. Bluetooth Speaker
    // Most portable Bluetooth speakers are bass-boosted and mid-scooped.
    // ### Sub-bass −1 dB
    // Controls excessive DSP bass boosting.
    // ### Bass 0 dB
    // Leave punch intact.
    // ### Low-mid −1 dB
    // Reduces muddiness common in small sealed enclosures.
    // ### Mid 0 dB
    // Reference.
    // ### High-mid +1 dB
    // Restores clarity lost in bass-heavy tuning.
    // ### Presence +1 dB
    // Improves vocal intelligibility.
    // ### Brilliance / Air 0 dB
    // Most Bluetooth speakers already boost highs enough.
    //
    // # 5. Car Speakers
    // Car cabins introduce strong acoustic coloration.
    // ### Sub-bass −3 dB
    // Cabin gain amplifies very low frequencies.
    // Cut prevents boomy bass.
    // ### Bass −1 dB
    // Control resonance from car panels and cabin reflections.
    // ### Low-mid −2 dB
    // Car interiors often emphasize **200–300 Hz**, creating muddiness.
    // Cut improves clarity.
    // ### Mid 0 dB
    // Neutral anchor.
    // ### High-mid +1 dB
    // Improves articulation over road noise.
    // ### Presence +2 dB
    // Critical for **speech intelligibility** while driving.
    // ### Brilliance +1 dB
    // Adds sparkle.
    // ### Air 0 dB
    // Avoid excessive brightness from windshield reflections.
    //
    // # 6. AirPlay External Speakers
    // Assumes higher-quality external speakers, so minimal correction.
    // ### Sub-bass −1 dB
    // Prevents over-excursion in bass-heavy tracks.
    // ### Bass 0 dB
    // External speakers typically reproduce bass in this range well.
    // ### Low-mid −1 dB
    // Reduces potential room boom.
    // ### Mid 0 dB
    // Reference.
    // ### High-mid +1 dB
    // Improves clarity and instrument definition.
    // ### Presence +1 dB
    // Enhances vocals.
    // ### Brilliance +1 dB
    // Adds detail.
    // ### Air +1 dB
    // Enhances openness for high-quality speakers.
    //
    // # 7. Design Philosophy Behind These Numbers
    // The corrections follow three core DSP principles:
    // ### Protect hardware
    // Low-frequency cuts prevent:
    // * distortion
    // * clipping
    // * driver damage
    // ### Counteract common acoustic coloration
    // Each speaker type has predictable response errors:
    // | Device     | Typical Problem     |
    // | ---------- | ------------------- |
    // | Phone      | no bass, weak highs |
    // | Laptop     | boxy mids           |
    // | Bluetooth  | bass heavy          |
    // | Car        | cabin resonance     |
    // | Headphones | treble fatigue      |
    // The EQ counters these tendencies.
    // ### Improve intelligibility
    // Most systems boost 2–4 kHz because that band carries:
    // * speech intelligibility
    // * instrument attack
    // * musical clarity
    // # 8. Why the Corrections Are Small
    // Notice all gains are roughly within: -4 dB  →  +3 dB
    // This is intentional because:
    // * large corrections cause phase artifacts
    // * large boosts cause clipping
    // * real speaker responses vary by model
    // Small adjustments produce consistent results across many devices.
    //
    //  In summary
    // The EQ table is a device-aware correction layer that:
    // 1. protects small speakers from unplayable bass
    // 2. reduces typical coloration of each speaker type
    // 3. improves clarity and intelligibility
    // 4. leaves most tonal shaping to **content analysis, bass synthesis, and dynamic processing**

    public func getEQGains () -> EQGains {

        switch self {

        case .PhoneSpeaker:
            // iPhone           [-4 dB, -1 dB]       [ 1 dB, 0 dB, 2 dB]            [3 dB,  2 dB,  1 dB]
            return EQGains (
                subBass: -4, bass: -1,
                lowMid: 1, mid: 0, highMid: 2,
                presence: 3, brilliance: 2, air: 1)

        case .BuiltInSpeaker:
            // Built-In         [-2 dB,  0 dB]       [-1 dB, 0 dB, 1 dB]            [2 dB,  1 dB,  1 dB]
            return EQGains (
                subBass: -2, bass: 0,
                lowMid: -1, mid: 0, highMid: 1,
                presence: 2, brilliance: 1, air: 1)

        case .Headphone:
            // Headphones       [-1 dB,  0 dB]       [ 0 dB, 0 dB, 0 dB]            [0 dB, -1 dB, -1 dB]
            return EQGains (
                subBass: -1, bass: 0,
                lowMid: 0, mid: 0, highMid: 0,
                presence: 0, brilliance: -1, air: -1)

        case .BluetoothSpeaker:
            // Bluetooth        [-1 dB,  0 dB]       [-1 dB, 0 dB, 1 dB]            [1 dB,  0 dB,  0 dB]
            return EQGains (
                subBass: -1, bass: 0,
                lowMid: -1, mid: 0, highMid: 1,
                presence: 1, brilliance: 0, air: 0)

        case .CarSpeaker:
            // Car Speakers     [-3 dB, -1 dB]       [-2 dB, 0 dB, 1 dB]            [2 dB,  1 dB,  0 dB]
            return EQGains (
                subBass: -3, bass: -1,
                lowMid: -2, mid: 0, highMid: 1,
                presence: 2, brilliance: 1, air: 0)

        case .AirPlayExternal:
            // AirPlayExternal  [-1 dB,  0 dB]       [-1 dB, 0 dB, 1 dB]            [1 dB,  1 dB,  1 dB]
            return EQGains (
                subBass: -1, bass: 0,
                lowMid: -1, mid: 0, highMid: 1,
                presence: 1, brilliance: 1, air: 1)
        }
    }

    public func getReverbUnitScale () -> Float {

        switch self {

        case .PhoneSpeaker:
            // small speakers benefit from slight spatial enhancement
            return 1.15

        case .CarSpeaker:
            // car cabin already has strong reflections
            return 0.6

        case .Headphone:
            // headphones already provide spatial separation
            return 0.9

        default:
            return 1.0
        }
    }

    public func getDelayUnitScale () -> Float {

        switch self {

        case .PhoneSpeaker:
            return 1.1

        case .CarSpeaker:
            // delay can blur sound in car environments
            return 0.5

        case .Headphone:
            return 1.0

        default:
            return 1.0
        }
    }
} // SpeakerType

@available(macOS 10.15, *)
@available(iOS 13.0, *)
public class SpeakerTypeModel : Equatable, ObservableObject {
    public private(set) var speakerTypeList: [SpeakerType]
    public private(set) var currentSpeakerType: SpeakerType
    
    init (speakerTypeList: [SpeakerType], currentSpeakerType: SpeakerType) {
        self.speakerTypeList = speakerTypeList
        self.currentSpeakerType = currentSpeakerType
    }
    
    private func setCurrentFrom (speakerType: SpeakerType, propagateChange: Bool = false) {
        if self.currentSpeakerType == speakerType { return }
        self.currentSpeakerType = speakerType
        if propagateChange {
            self.objectWillChange.send ()
            NotificationCenter.default.post (name: .speakerTypeChange, object: speakerType)
        }
    }
    
    // This function is internal by design. Use the PlaylistSettings to set current SpeakerType for public access.
    func setCurrentFrom (rawValue: String, propagateChange: Bool = false) throws {
        for speakerType in self.speakerTypeList {
            if speakerType.rawValue != rawValue { continue }
            
            setCurrentFrom (speakerType: speakerType, propagateChange: propagateChange)
            return
        }
        
        // If rawValue cannot be matched then default to .BuiltInSpeaker
        setCurrentFrom (speakerType: .BuiltInSpeaker, propagateChange: propagateChange)
    }
    
    // Return the list of stored SpeakerType's and the current SpeakerType
    public static func load () -> SpeakerTypeModel {
        let speakerTypeList = SpeakerType.allCases
        let currentSpeakerType = speakerTypeList[0]
        
        let speakerTypeModel = SpeakerTypeModel (speakerTypeList: speakerTypeList, currentSpeakerType: currentSpeakerType)
        return speakerTypeModel
    }
    
    // Conform to Equatable
    public static func == (lhs: SpeakerTypeModel, rhs: SpeakerTypeModel) -> Bool {
        return lhs.currentSpeakerType == rhs.currentSpeakerType
    }
} // SpeakerTypeModel


public extension Notification.Name {
    static let speakerTypeChange = Notification.Name ("speakerTypeChange")
}

