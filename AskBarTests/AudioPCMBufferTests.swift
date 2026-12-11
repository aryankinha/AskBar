import Testing
import Foundation
import AVFoundation
import CoreMedia
@testable import AskBar

@MainActor
struct AudioPCMBufferTests {
    @Test func convertsMonoFloat32() throws {
        let sampleBuffer = try #require(makeSampleBuffer(
            channels: 1, isFloat: true, nonInterleaved: true,
            samples: [1, 2, 3, 4]
        ))
        let pcm = try #require(sampleBuffer.askBarPCMBuffer())

        #expect(pcm.frameLength == 4)
        #expect(pcm.format.channelCount == 1)
        let data = try #require(pcm.floatChannelData)
        #expect(Array(UnsafeBufferPointer(start: data[0], count: 4)) == [1, 2, 3, 4])
    }

    @Test func convertsInterleavedStereo() throws {
        let sampleBuffer = try #require(makeSampleBuffer(
            channels: 2, isFloat: true, nonInterleaved: false,
            samples: [10, 20, 11, 21, 12, 22, 13, 23]
        ))
        let pcm = try #require(sampleBuffer.askBarPCMBuffer())

        #expect(pcm.frameLength == 4)
        #expect(pcm.format.channelCount == 2)
        let data = try #require(pcm.floatChannelData)
        let count = Int(pcm.frameLength) * Int(pcm.format.channelCount)
        #expect(Array(UnsafeBufferPointer(start: data[0], count: count)) == [10, 20, 11, 21, 12, 22, 13, 23])
    }

    @Test func convertsPlanarStereo() throws {
        let sampleBuffer = try #require(makeSampleBuffer(
            channels: 2, isFloat: true, nonInterleaved: true,
            samples: [10, 11, 12, 13, 20, 21, 22, 23]
        ))
        let pcm = try #require(sampleBuffer.askBarPCMBuffer())

        #expect(pcm.frameLength == 4)
        #expect(pcm.format.channelCount == 2)
        let data = try #require(pcm.floatChannelData)
        #expect(Array(UnsafeBufferPointer(start: data[0], count: 4)) == [10, 11, 12, 13])
        #expect(Array(UnsafeBufferPointer(start: data[1], count: 4)) == [20, 21, 22, 23])
    }

    @Test func rejectsEmptySampleBuffer() {
        let sampleBuffer = makeSampleBuffer(
            channels: 1, isFloat: true, nonInterleaved: true,
            samples: []
        )
        #expect(sampleBuffer == nil || sampleBuffer?.askBarPCMBuffer() == nil)
    }

    // MARK: - Fixtures

    private func makeSampleBuffer(channels: UInt32,
                                  isFloat: Bool,
                                  nonInterleaved: Bool,
                                  samples: [Float]) -> CMSampleBuffer? {
        let payload = samples.withUnsafeBytes { Array($0) }
        guard !payload.isEmpty else { return nil }

        let asbd = makeASBD(channels: channels,
                            isFloat: isFloat,
                            bits: 32,
                            nonInterleaved: nonInterleaved)
        var mutableASBD = asbd
        var formatDescription: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(
            allocator: kCFAllocatorDefault,
            asbd: &mutableASBD,
            layoutSize: 0,
            layout: nil,
            magicCookieSize: 0,
            magicCookie: nil,
            extensions: nil,
            formatDescriptionOut: &formatDescription
        ) == noErr, let formatDescription else {
            return nil
        }

        var blockBuffer: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault,
            memoryBlock: nil,
            blockLength: payload.count,
            blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil,
            offsetToData: 0,
            dataLength: payload.count,
            flags: 0,
            blockBufferOut: &blockBuffer
        ) == kCMBlockBufferNoErr, let blockBuffer else {
            return nil
        }

        let replaceStatus = payload.withUnsafeBytes { raw in
            CMBlockBufferReplaceDataBytes(
                with: raw.baseAddress!,
                blockBuffer: blockBuffer,
                offsetIntoDestination: 0,
                dataLength: payload.count
            )
        }
        guard replaceStatus == kCMBlockBufferNoErr else { return nil }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: CMTimeScale(asbd.mSampleRate)),
            presentationTimeStamp: .zero,
            decodeTimeStamp: .invalid
        )
        var sampleSize = Int(asbd.mBytesPerFrame)
        let frameCount = samples.count / Int(max(1, channels))

        var sampleBuffer: CMSampleBuffer?
        guard CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault,
            dataBuffer: blockBuffer,
            formatDescription: formatDescription,
            sampleCount: frameCount,
            sampleTimingEntryCount: 1,
            sampleTimingArray: &timing,
            sampleSizeEntryCount: 1,
            sampleSizeArray: &sampleSize,
            sampleBufferOut: &sampleBuffer
        ) == noErr, let sampleBuffer else {
            return nil
        }
        return sampleBuffer
    }

    private func makeASBD(channels: UInt32,
                          isFloat: Bool,
                          bits: UInt32,
                          nonInterleaved: Bool) -> AudioStreamBasicDescription {
        var asbd = AudioStreamBasicDescription()
        asbd.mSampleRate = 16_000
        asbd.mFormatID = kAudioFormatLinearPCM
        var flags: AudioFormatFlags = kAudioFormatFlagIsPacked
        flags |= isFloat ? kAudioFormatFlagIsFloat : kAudioFormatFlagIsSignedInteger
        if nonInterleaved { flags |= kAudioFormatFlagIsNonInterleaved }
        asbd.mFormatFlags = flags
        asbd.mBytesPerPacket = nonInterleaved ? bits / 8 : (bits / 8) * channels
        asbd.mFramesPerPacket = 1
        asbd.mBytesPerFrame = nonInterleaved ? bits / 8 : (bits / 8) * channels
        asbd.mChannelsPerFrame = channels
        asbd.mBitsPerChannel = bits
        return asbd
    }
}
