//
//  VirtualBassAudioUnit.swift
//  Playlist
//
//  Created by Deepak Malkan on 3/11/26.
//

import AVFoundation
import Atomics
import MyUtilLib

final class HarmonicBassDSP {
    
    private var lowL: Float = 0
    private var lowR: Float = 0
    private var bassEnvL: Float = 0
    private var bassEnvR: Float = 0
    private var hpL: Float = 0
    private var hpR: Float = 0
    
    // alpha is bass extraction filter
    // * Increase alpha
    //      more bass frequencies detected
    //      more harmonics generated
    //      risk of muddy sound
    // * Decrease alpha
    //      only deep bass detected
    //      cleaner but weaker effect
    // 0 < alpha < 1
    // DSP-practical values are much smaller.
    // Typical useful range
    // alpha    Approx cutoff (@44.1kHz)    Result
    // 0.003    ~20 Hz    extremely deep sub-bass
    // 0.005    ~35 Hz    deep bass
    // 0.01    ~70 Hz    good virtual bass range
    // 0.02    ~140 Hz    includes upper bass
    // 0.05    ~350 Hz    starts affecting vocals
    
    // mix controls how strongly the synthesized harmonic is blended with the original signal.
    // * Increase mix
    //      stronger perceived bass
    //      risk of distortion
    // * Decrease mix
    //      more subtle effect
    // Practical range
    // mix    Result
    // 0      effect off
    // 0.2    very subtle
    // 0.5    noticeable
    // 0.7    strong but clean
    // 1.0    very strong
    // 1.5    risk of distortion
    
    // Idea: Bass-Energy Tracking
    // Instead of always adding the same harmonic level, compute a bass envelope from the extracted bass.
    // Example envelope detector:
    // bassEnv += envAlpha * (abs(low) - bassEnv)
    // This produces a smooth bass energy estimate.
    // The envelope detector uses the same one-pole structure:
    // e[n] = e[n-1] + \beta (|x[n]| - e[n-1])
    // Where:
    // β is a slow smoothing coefficient.
    func process (left inputL: Float, right inputR: Float) -> (Float, Float) {

        // --- Tunable parameters ---
        let alpha: Float = 0.008      // tighter bass extraction (~40–60 Hz) .. see discussion above
        let mix: Float = 1.5          // final blend .. see discussion above
        let drive: Float = 6.0        // nonlinear drive
        let harmonicGain: Float = 2.0 // harmonic boost

        let hpAlpha: Float = 0.05      // harmonic high-pass
        let envAlpha: Float = 0.01     // bass envelope smoothing

        // --- Step 1: Extract deep bass ---
        lowL += alpha * (inputL - lowL)
        lowR += alpha * (inputR - lowR)

        // --- Step 2: Track bass energy ---
        bassEnvL += envAlpha * (abs(lowL) - bassEnvL)
        bassEnvR += envAlpha * (abs(lowR) - bassEnvR)

        // --- Step 3: Harmonic generator ---
        var harmL = (tanhf(lowL * drive) - lowL) * harmonicGain
        var harmR = (tanhf(lowR * drive) - lowR) * harmonicGain

        // --- Step 4: High-pass harmonics ---
        hpL += hpAlpha * (harmL - hpL)
        hpR += hpAlpha * (harmR - hpR)

        harmL -= hpL
        harmR -= hpR

        // --- Step 5: Dynamic harmonic scaling ---
        harmL *= bassEnvL * 4.0
        harmR *= bassEnvR * 4.0

        // --- Step 6: Mix with original ---
        let outL = inputL + mix * harmL
        let outR = inputR + mix * harmR

        return (outL, outR)
    }
    
    func processOld (left inputL: Float, right inputR: Float) -> (Float, Float) {

        // --- Tunable parameters ---
        let alpha: Float = 0.008      // tighter bass extraction (~40–60 Hz) .. see discussion above
        let mix: Float = 0.9          // final blend .. see discussion above
        let drive: Float = 6.0        // nonlinear drive
        let harmonicGain: Float = 2.0 // harmonic boost

        // --- Step 1: Extract deep bass only ---
        lowL += alpha * (inputL - lowL)
        lowR += alpha * (inputR - lowR)

        // --- Step 2: Harmonic generation from deep bass ---
        let harmL = (tanhf(lowL * drive) - lowL) * harmonicGain
        let harmR = (tanhf(lowR * drive) - lowR) * harmonicGain

        // --- Step 3: Mix harmonics with original signal ---
        let outL = inputL + mix * harmL
        let outR = inputR + mix * harmR

        return (outL, outR)
    }
}


// The VirtualBassAudioUnit is used to simulate bass for small speakers. Note that VirtualBassAudioUnit is an AUAudioUnit.
// The underlying theory .. works by overlaying the sub-bass and bass frequency values over their higher octave harmonics
@available(iOS 15.0, *)
final class VirtualBassAudioUnit: AUAudioUnit {

    private var inputBus: AUAudioUnitBus!
    private var outputBus: AUAudioUnitBus!

    private var inputBusArray: AUAudioUnitBusArray!
    private var outputBusArray: AUAudioUnitBusArray!
    
    private var isActiveFlag = ManagedAtomic (false)

    private let dsp = HarmonicBassDSP ()

    override init (componentDescription: AudioComponentDescription, options: AudioComponentInstantiationOptions = []) throws {

        try super.init (componentDescription: componentDescription, options: options)

        let format = AVAudioFormat (standardFormatWithSampleRate: 44100, channels: 2)!

        inputBus = try AUAudioUnitBus (format: format)
        outputBus = try AUAudioUnitBus (format: format)

        inputBusArray = AUAudioUnitBusArray (audioUnit: self, busType: .input, busses: [inputBus])
        outputBusArray = AUAudioUnitBusArray (audioUnit: self, busType: .output, busses: [outputBus])
    }

    override var inputBusses: AUAudioUnitBusArray { inputBusArray }
    override var outputBusses: AUAudioUnitBusArray { outputBusArray }

    var isActive: Bool {
            get {
                isActiveFlag.load (ordering: .relaxed)
            }
            set {
                isActiveFlag.store (newValue, ordering: .relaxed)
            }
        }

    static let componentDescription = AudioComponentDescription (
        componentType: kAudioUnitType_Effect,
        componentSubType: 0x76627373,      // 'vbss'
        componentManufacturer: 0x594F504C, // 'YOPL'
        componentFlags: 0,
        componentFlagsMask: 0
    )
    
    nonisolated(unsafe) private static var registered: Bool = false
    
    static func registerAudioUnit () {
        if registered { return }

        AUAudioUnit.registerSubclass (VirtualBassAudioUnit.self, as: VirtualBassAudioUnit.componentDescription, name: "YoPlay Virtual Bass", version: 1)
        
        registered = true
    }
}

@available(iOS 15.0, *)
extension VirtualBassAudioUnit {

    override var internalRenderBlock: AUInternalRenderBlock {

        let dsp = self.dsp

        return { actionFlags,
                 timestamp,
                 frameCount,
                 outputBusNumber,
                 outputData,
                 realtimeEventListHead,
                 pullInputBlock in

            guard let pullInputBlock = pullInputBlock else {
                return kAudioUnitErr_NoConnection
            }

            // Pull audio from upstream node
            let status = pullInputBlock (actionFlags, timestamp, frameCount, 0, outputData)
            if status != noErr {
                return status
            }

            let buffers = UnsafeMutableAudioBufferListPointer (outputData)

            let leftPtr = buffers[0].mData!.assumingMemoryBound (to: Float.self)
            let rightPtr = buffers.count > 1 ? buffers[1].mData!.assumingMemoryBound (to: Float.self) : leftPtr

            let isActive = self.isActive
            for frame in 0..<Int(frameCount) {

                let l = leftPtr[frame]
                let r = rightPtr[frame]

                if isActive {
                    // The process function does the real work
                    let (pl, pr) = dsp.process (left: l, right: r)
                    
                    leftPtr[frame] = pl
                    rightPtr[frame] = pr
                } else {
                    leftPtr[frame] = l
                    rightPtr[frame] = r
                }
            }

            return noErr
        }
    }
} // VirtualBassAudioUnit

// VirtualBassAudioUnitProvider is to workaround a compiler warning. The key is the @unchecked.
// AvAudioUnit is an async function, which caused the compiler warning.
// Ideally to remove the @unchecked, the caller class object will also need to be Sendable.
// But that is a significant change. TBD.
@available(macOS 12.0, *)
@available(iOS 15.0, *)
final class VirtualBassAudioUnitProvider: @unchecked Sendable {

    private(set) var avUnit: AVAudioUnit?

    init () {
        VirtualBassAudioUnit.registerAudioUnit ()
        AVAudioUnit.instantiate (with: VirtualBassAudioUnit.componentDescription, options: [] ) { [weak self] avUnit, error in
            if let error {
                AppLog.error ("Instantiation error: \(error)")
            }
            self?.avUnit = avUnit
        }
    }
}
