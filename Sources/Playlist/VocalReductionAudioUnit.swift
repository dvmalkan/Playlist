//
//  VocalReductionAudioUnit.swift
//  Playlist
//
//  Created by Deepak Malkan on 11/15/26.
//

import AVFoundation
import Atomics
import MyUtilLib

final class VocalReductionDSP {

    // reduction factor is from 0 to 1.0. At 1.0, reduction factor has no effect. At 0.0, maximum center cancellation
    func process (left inputL: Float, right inputR: Float, reduction: Float) -> (Float, Float) {

        let mid = (inputL + inputR) * 0.5
        let side = (inputL - inputR) * 0.5

        let reducedMid = mid * reduction

        let outputL = reducedMid + side
        let outputR = reducedMid - side

        return (outputL, outputR)
    }
}

@available(iOS 15.0, *)
final class VocalReductionAudioUnit: AUAudioUnit {

    private var inputBus: AUAudioUnitBus!
    private var outputBus: AUAudioUnitBus!

    private var inputBusArray: AUAudioUnitBusArray!
    private var outputBusArray: AUAudioUnitBusArray!

    private let dsp = VocalReductionDSP ()

    // Store Float as its UInt32 bit pattern for atomic access.
    private let reductionFlag = ManagedAtomic<UInt32> (
        Float (1.0).bitPattern
    )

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

    // 0.0 = maximum center cancellation
    // 1.0 = original signal
    var reduction: Float {
        get {
            Float (bitPattern: reductionFlag.load (ordering: .relaxed))
        }
        set {
            let value = newValue.isFinite ? min (1.0, max (0.0, newValue)) : 1.0
            reductionFlag.store (value.bitPattern, ordering: .relaxed)
        }
    }

    static let componentDescription = AudioComponentDescription (
        componentType: kAudioUnitType_Effect,
        componentSubType: 0x76726564,       // 'vred'
        componentManufacturer: 0x594F504C,  // 'YOPL'
        componentFlags: 0,
        componentFlagsMask: 0
    )

    nonisolated(unsafe) private static var registered: Bool = false

    static func registerAudioUnit () {
        if registered { return }

        AUAudioUnit.registerSubclass (VocalReductionAudioUnit.self, as: VocalReductionAudioUnit.componentDescription, name: "YoPlay Vocal Reduction", version: 1)

        registered = true
    }
}

@available(iOS 15.0, *)
extension VocalReductionAudioUnit {

    override var internalRenderBlock: AUInternalRenderBlock {

        let dsp = self.dsp
        let reductionFlag = self.reductionFlag

        return {
            actionFlags,
            timestamp,
            frameCount,
            outputBusNumber,
            outputData,
            realtimeEventListHead,
            pullInputBlock in

            guard let pullInputBlock = pullInputBlock else {
                return kAudioUnitErr_NoConnection
            }

            // Pull audio from upstream node.
            let status = pullInputBlock (actionFlags, timestamp, frameCount, 0, outputData)
            if status != noErr {
                return status
            }

            let buffers = UnsafeMutableAudioBufferListPointer (outputData)

            // Expect stereo, non-interleaved Float audio.
            guard buffers.count == 2,
                  let leftData = buffers[0].mData,
                  let rightData = buffers[1].mData else {
                return kAudioUnitErr_FormatNotSupported
            }

            let leftPtr = leftData.assumingMemoryBound (to: Float.self)
            let rightPtr = rightData.assumingMemoryBound (to: Float.self)

            let reduction = Float (bitPattern: reductionFlag.load (ordering: .relaxed))

            // No processing necessary when fully bypassed.
            if reduction >= 1.0 {
                return noErr
            }

            for frame in 0..<Int (frameCount) {

                let inputL = leftPtr[frame]
                let inputR = rightPtr[frame]

                let (outputL, outputR) = dsp.process (left: inputL, right: inputR, reduction: reduction)

                leftPtr[frame] = outputL
                rightPtr[frame] = outputR
            }

            return noErr
        }
    }
}

@available(macOS 12.0, *)
@available(iOS 15.0, *)
final class VocalReductionAudioUnitProvider: @unchecked Sendable {

    private(set) var avUnit: AVAudioUnit?

    init () {

        VocalReductionAudioUnit.registerAudioUnit ()

        AVAudioUnit.instantiate (with: VocalReductionAudioUnit.componentDescription, options: []) { [weak self] avUnit, error in
            if let error {
                AppLog.error ("VocalReductionAudioUnit instantiation error: \(error)")
            }

            self?.avUnit = avUnit
        }
    }
}
