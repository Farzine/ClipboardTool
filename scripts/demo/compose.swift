// Post-production for the demo video, using only Apple frameworks (no ffmpeg needed).
//
//   swift compose.swift <raw.mov> <captions.tsv> <icon.png> <out.mp4> <out.gif> [gifStart] [gifSeconds]
//
// captions.tsv: one "start<TAB>end<TAB>text" line per step, in seconds of the raw recording.
// Output: title card + recording with lower-third captions + end card, 1920×1080, 30 fps, H.264.
// The GIF is a short loop cut from the finished video.
import AppKit
import AVFoundation
import ImageIO
import QuartzCore
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 6 else {
    FileHandle.standardError.write("usage: compose.swift raw.mov captions.tsv icon.png out.mp4 out.gif [gifStart] [gifSeconds]\n".data(using: .utf8)!)
    exit(2)
}
let rawURL = URL(fileURLWithPath: args[1])
let captionsURL = URL(fileURLWithPath: args[2])
let iconURL = URL(fileURLWithPath: args[3])
let mp4URL = URL(fileURLWithPath: args[4])
let gifURL = URL(fileURLWithPath: args[5])
let gifStart = args.count > 6 ? Double(args[6]) ?? 3 : 3
let gifSeconds = args.count > 7 ? Double(args[7]) ?? 10 : 10

let renderSize = CGSize(width: 1920, height: 1080)
let cardSeconds = 2.5
let accent = CGColor(red: 0.282, green: 0.647, blue: 0.741, alpha: 1)

struct Caption { let start: Double; let end: Double; let text: String }
let captions: [Caption] = (try String(contentsOf: captionsURL, encoding: .utf8))
    .split(separator: "\n")
    .compactMap { line in
        let parts = line.split(separator: "\t", maxSplits: 2).map(String.init)
        guard parts.count == 3, let s = Double(parts[0]), let e = Double(parts[1]) else { return nil }
        return Caption(start: s, end: e, text: parts[2])
    }

func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }

// MARK: - Timeline: frozen first frame (title) + recording + frozen last frame (end card)

let asset = AVURLAsset(url: rawURL)
guard let source = try await asset.loadTracks(withMediaType: .video).first else { fatalError("no video track in \(rawURL.path)") }
// Drop the idle tail after the last step.
let fullDuration = try await asset.load(.duration)
let sourceDuration = captions.map(\.end).max().map { CMTimeMinimum(fullDuration, time($0 + 1.2)) } ?? fullDuration
let naturalSize = try await source.load(.naturalSize)

let composition = AVMutableComposition()
let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
let frame = time(1.0 / 30)
try track.insertTimeRange(CMTimeRange(start: .zero, duration: sourceDuration), of: source, at: .zero)
try track.insertTimeRange(CMTimeRange(start: .zero, duration: frame), of: source, at: .zero)
track.scaleTimeRange(CMTimeRange(start: .zero, duration: frame), toDuration: time(cardSeconds))
let tailStart = CMTimeSubtract(sourceDuration, frame)
let endAt = composition.duration
try track.insertTimeRange(CMTimeRange(start: tailStart, duration: frame), of: source, at: endAt)
track.scaleTimeRange(CMTimeRange(start: endAt, duration: frame), toDuration: time(cardSeconds))
let total = composition.duration.seconds

// MARK: - Overlays

func fadeAnimation(_ layer: CALayer, from start: Double, to end: Double, fade: Double = 0.35) {
    layer.opacity = 0
    let animation = CAKeyframeAnimation(keyPath: "opacity")
    var times: [Double] = []
    var values: [Float] = []
    if start <= 0 {
        times = [0, end - fade, end, total]; values = [1, 1, 0, 0]
    } else if end >= total {
        times = [0, start, start + fade, total]; values = [0, 0, 1, 1]
    } else {
        times = [0, start, start + fade, end - fade, end, total]; values = [0, 0, 1, 1, 0, 0]
    }
    animation.keyTimes = times.map { NSNumber(value: $0 / total) }
    animation.values = values
    animation.duration = total
    animation.beginTime = AVCoreAnimationBeginTimeAtZero
    animation.isRemovedOnCompletion = false
    animation.fillMode = .both
    layer.add(animation, forKey: "fade")
}

/// Text drawn into a bitmap; CATextLayer doesn't reliably render in offline video export.
func textLayer(_ text: String, size: CGFloat, weight: NSFont.Weight, color: CGColor, width: CGFloat) -> CALayer {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    let attributed = NSAttributedString(string: text, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: NSColor(cgColor: color)!,
        .paragraphStyle: paragraph,
    ])
    let bounds = attributed.boundingRect(with: CGSize(width: width, height: 400), options: [.usesLineFragmentOrigin])
    let height = ceil(bounds.height)
    let image = NSImage(size: CGSize(width: width, height: height), flipped: false) { rect in
        attributed.draw(with: rect, options: [.usesLineFragmentOrigin])
        return true
    }
    let layer = CALayer()
    layer.contents = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    layer.frame = CGRect(x: 0, y: 0, width: width, height: height)
    layer.setValue(ceil(attributed.size().width), forKey: "textWidth")
    return layer
}

func card(title: String, subtitle: String) -> CALayer {
    let layer = CAGradientLayer()
    layer.frame = CGRect(origin: .zero, size: renderSize)
    layer.colors = [CGColor(red: 0.05, green: 0.07, blue: 0.10, alpha: 1), CGColor(red: 0.06, green: 0.20, blue: 0.25, alpha: 1)]
    layer.startPoint = CGPoint(x: 0, y: 1)
    layer.endPoint = CGPoint(x: 1, y: 0)
    if let image = NSImage(contentsOf: iconURL)?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
        let icon = CALayer()
        icon.contents = image
        icon.frame = CGRect(x: (renderSize.width - 220) / 2, y: 560, width: 220, height: 220)
        layer.addSublayer(icon)
    }
    let titleLayer = textLayer(title, size: 76, weight: .bold, color: .white, width: 1600)
    titleLayer.position = CGPoint(x: renderSize.width / 2, y: 470)
    layer.addSublayer(titleLayer)
    let subtitleLayer = textLayer(subtitle, size: 36, weight: .medium, color: CGColor(gray: 1, alpha: 0.72), width: 1600)
    subtitleLayer.position = CGPoint(x: renderSize.width / 2, y: 385)
    layer.addSublayer(subtitleLayer)
    return layer
}

func lowerThird(_ text: String) -> CALayer {
    let label = textLayer(text, size: 38, weight: .semibold, color: .white, width: 1500)
    let width = (label.value(forKey: "textWidth") as! CGFloat) + 90
    let height = label.frame.height + 34
    let pill = CALayer()
    pill.frame = CGRect(x: (renderSize.width - width) / 2, y: 64, width: width, height: height)
    pill.backgroundColor = CGColor(gray: 0.05, alpha: 0.78)
    pill.cornerRadius = height / 2
    pill.borderColor = accent
    pill.borderWidth = 2
    label.frame = CGRect(x: (width - label.frame.width) / 2, y: (height - label.frame.height) / 2,
                         width: label.frame.width, height: label.frame.height)
    pill.addSublayer(label)
    return pill
}

let parent = CALayer()
parent.frame = CGRect(origin: .zero, size: renderSize)
let videoLayer = CALayer()
videoLayer.frame = parent.frame
parent.addSublayer(videoLayer)

for caption in captions {
    let layer = lowerThird(caption.text)
    fadeAnimation(layer, from: cardSeconds + caption.start, to: cardSeconds + caption.end)
    parent.addSublayer(layer)
}
let titleCard = card(title: "Clipboard Tool", subtitle: "Everything you copy, one shortcut away")
fadeAnimation(titleCard, from: 0, to: cardSeconds)
parent.addSublayer(titleCard)
let endCard = card(title: "Clipboard Tool", subtitle: "Private, local clipboard history for macOS 14 and later")
fadeAnimation(endCard, from: total - cardSeconds, to: total)
parent.addSublayer(endCard)

// MARK: - Export MP4

let scale = renderSize.width / naturalSize.width
let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
layerInstruction.setTransform(CGAffineTransform(scaleX: scale, y: scale), at: .zero)
let instruction = AVMutableVideoCompositionInstruction()
instruction.timeRange = CMTimeRange(start: .zero, duration: composition.duration)
instruction.layerInstructions = [layerInstruction]
let videoComposition = AVMutableVideoComposition()
videoComposition.renderSize = renderSize
videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
videoComposition.instructions = [instruction]
videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: videoLayer, in: parent)

try? FileManager.default.removeItem(at: mp4URL)
guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPreset1920x1080) else { fatalError("no export session") }
export.videoComposition = videoComposition
export.outputURL = mp4URL
export.outputFileType = .mp4
if #available(macOS 15, *) {
    try await export.export(to: mp4URL, as: .mp4)
} else {
    await export.export()
    if let error = export.error { throw error }
}
print(String(format: "mp4: %@ (%.1f s)", mp4URL.path, total))

// MARK: - Export GIF

func writeGIF(width: CGFloat, fps: Double) async throws -> Int {
    let video = AVURLAsset(url: mp4URL)
    let generator = AVAssetImageGenerator(asset: video)
    generator.maximumSize = CGSize(width: width, height: width * 9 / 16)
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    let count = Int(gifSeconds * fps)
    try? FileManager.default.removeItem(at: gifURL)
    guard let destination = CGImageDestinationCreateWithURL(gifURL as CFURL, UTType.gif.identifier as CFString, count, nil) else {
        fatalError("cannot create GIF")
    }
    CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    let frameProperties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / fps]] as CFDictionary
    for index in 0..<count {
        let (image, _) = try await generator.image(at: time(cardSeconds + gifStart + Double(index) / fps))
        CGImageDestinationAddImage(destination, image, frameProperties)
    }
    guard CGImageDestinationFinalize(destination) else { fatalError("GIF finalize failed") }
    return (try FileManager.default.attributesOfItem(atPath: gifURL.path)[.size] as? Int) ?? 0
}

// Step down until the GIF fits the 8 MB README budget.
for (width, fps) in [(960.0, 12.0), (840.0, 12.0), (720.0, 10.0), (600.0, 10.0)] {
    let bytes = try await writeGIF(width: width, fps: fps)
    print(String(format: "gif: %.0f px, %.0f fps, %.1f MB", width, fps, Double(bytes) / 1_048_576))
    if bytes < 8_000_000 { break }
}
