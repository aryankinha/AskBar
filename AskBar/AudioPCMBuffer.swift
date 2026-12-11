//
//  AudioPCMBuffer.swift
//  AskBar
//
//  Converts a ScreenCaptureKit audio CMSampleBuffer into an AVAudioPCMBuffer.
//  Uses CoreMedia's PCM copy so interleaved, planar, mono, and stereo layouts
//  are all handled correctly (and non-contiguous block buffers are safe).
//

import Foundation
import AVFoundation
import CoreMedia

extension CMSampleBuffer {
    nonisolated func askBarPCMBuffer() -> AVAudioPCMBuffer? {
        guard CMSampleBufferDataIsReady(self),
              let formatDescription = CMSampleBufferGetFormatDescription(self),
              let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription) else {
            return nil
        }

        var asbd = asbdPtr.pointee
        guard let format = AVAudioFormat(streamDescription: &asbd) else { return nil }

        let sampleCount = CMSampleBufferGetNumSamples(self)
        guard sampleCount > 0, sampleCount <= Int(Int32.max) else { return nil }
        let frameCount = AVAudioFrameCount(sampleCount)

        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount

        let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(
            self,
            at: 0,
            frameCount: Int32(sampleCount),
            into: buffer.mutableAudioBufferList
        )
        guard status == noErr else { return nil }
        return buffer
    }
}
