// Cuts simulator recordings into an App Store app preview: H.264, 30 fps, stereo AAC with the game's theme.
//   swift scripts/make_preview.swift out.mp4 1920x886 theme.wav bitrate clip.mov:start:length ...
import AVFoundation
import CoreImage

let a = CommandLine.arguments
let out = URL(fileURLWithPath: a[1])
let dims = a[2].split(separator: "x").map { Int($0)! }
let size = CGSize(width: dims[0], height: dims[1])
let bitrate = Int(a[4])!
let fps: Int32 = 30

let comp = AVMutableComposition()
let video = comp.addMutableTrack(withMediaType: .video, preferredTrackID: 1)!
let audio = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: 2)!
var cursor = CMTime.zero
var rotate = false
for spec in a[5...] {
    let p = spec.split(separator: ":").map(String.init)
    let asset = AVURLAsset(url: URL(fileURLWithPath: p[0]))
    let track = try await asset.loadTracks(withMediaType: .video)[0]
    let natural = try await track.load(.naturalSize)
    rotate = natural.height > natural.width
    let total = try await asset.load(.duration).seconds
    let start = Double(p[1])!, length = min(Double(p[2])!, total - Double(p[1])!)
    let range = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600), duration: CMTime(seconds: length, preferredTimescale: 600))
    try video.insertTimeRange(range, of: track, at: cursor)
    cursor = cursor + range.duration
    print(p[0].split(separator: "/").last!, "length", length, "of", total)
}
let theme = AVURLAsset(url: URL(fileURLWithPath: a[3]))
let music = try await theme.loadTracks(withMediaType: .audio)[0]
let themeLength = try await theme.load(.duration)
var filled = CMTime.zero
while filled < cursor {
    let part = min(themeLength, cursor - filled)
    try audio.insertTimeRange(CMTimeRange(start: .zero, duration: part), of: music, at: filled)
    filled = filled + part
}
let mix = AVMutableAudioMix()
let level = AVMutableAudioMixInputParameters(track: audio)
level.setVolumeRamp(fromStartVolume: 0.8, toEndVolume: 0, timeRange: CMTimeRange(start: cursor - CMTime(seconds: 1, preferredTimescale: 600), duration: CMTime(seconds: 1, preferredTimescale: 600)))
mix.inputParameters = [level]

let turned = rotate
let videoComp = try await AVMutableVideoComposition.videoComposition(with: comp) { request in
    var image = request.sourceImage
    if turned { image = image.oriented(.left) }
    image = image.transformed(by: CGAffineTransform(translationX: -image.extent.minX, y: -image.extent.minY))
    let scale = max(size.width / image.extent.width, size.height / image.extent.height)
    image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale), highQualityDownsample: true)
    image = image.transformed(by: CGAffineTransform(translationX: (size.width - image.extent.width) / 2, y: (size.height - image.extent.height) / 2))
    request.finish(with: image.cropped(to: CGRect(origin: .zero, size: size)), context: nil)
}
videoComp.renderSize = size
// Without this the output copies the recording's own 60+ fps timing, which App Store Connect rejects.
videoComp.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
videoComp.frameDuration = CMTime(value: 1, timescale: fps)

try? FileManager.default.removeItem(at: out)
let reader = try AVAssetReader(asset: comp)
let vOut = AVAssetReaderVideoCompositionOutput(videoTracks: [video], videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
vOut.videoComposition = videoComp
let aOut = AVAssetReaderAudioMixOutput(audioTracks: [audio], audioSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2])
aOut.audioMix = mix
reader.add(vOut); reader.add(aOut)
let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
writer.shouldOptimizeForNetworkUse = true
let vIn = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: dims[0], AVVideoHeightKey: dims[1],
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: bitrate, AVVideoProfileLevelKey: AVVideoProfileLevelH264High40, AVVideoExpectedSourceFrameRateKey: fps, AVVideoMaxKeyFrameIntervalKey: 60]])
let aIn = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 256_000])
writer.add(vIn); writer.add(aIn)
reader.startReading(); writer.startWriting(); writer.startSession(atSourceTime: .zero)
func pump(_ input: AVAssetWriterInput, _ output: AVAssetReaderOutput, _ label: String) async {
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
        input.requestMediaDataWhenReady(on: DispatchQueue(label: label)) {
            while input.isReadyForMoreMediaData {
                guard let sample = output.copyNextSampleBuffer() else { input.markAsFinished(); c.resume(); return }
                input.append(sample)
            }
        }
    }
}
async let v: Void = pump(vIn, vOut, "v")
async let s: Void = pump(aIn, aOut, "a")
_ = await (v, s)
await writer.finishWriting()
print(writer.status == .completed ? "done \(cursor.seconds)s" : "failed \(String(describing: writer.error)) \(String(describing: reader.error))")
