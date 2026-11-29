// Adds a soundtrack to the finished demo video, synced to what happens on screen:
// - a soft synthesized music bed whose chord changes with every new caption,
// - a UI sound on every visible action (pop for clicks and tab switches, tick for small changes
//   such as arrow keys, whoosh for the theme switch),
// - a chime on the title card and on the end card.
// The timing is read from the video itself, so it works on any make_demo.sh output.
// Apple frameworks only; the video track is copied without re-encoding.
//
//   xcrun swiftc -O add_audio.swift -o add_audio && ./add_audio <in.mp4> <out.mp4>
import AVFoundation

let args = CommandLine.arguments
guard args.count == 3 else {
    FileHandle.standardError.write("usage: add_audio <in.mp4> <out.mp4>\n".data(using: .utf8)!)
    exit(2)
}
let inURL = URL(fileURLWithPath: args[1])
let outURL = URL(fileURLWithPath: args[2])
let cardSeconds = 2.5 // title and end card length, as in compose.swift
let rate = 48_000.0

// MARK: - Read the video

/// Per frame: how much the app area changed, how much the caption area changed, and how bright the
/// caption area is (a caption pill is dark; the backdrop behind it is light).
struct Frame { let t: Double; let app: Double; let captionChange: Double; let captionLuma: Double }

func analyse(_ track: AVAssetTrack, of asset: AVAsset) throws -> [Frame] {
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    ])
    reader.add(output)
    reader.startReading()
    var frames: [Frame] = []
    var previousApp: [Int] = []
    var previousCaption: [Int] = []
    while let buffer = output.copyNextSampleBuffer() {
        guard let pixels = CMSampleBufferGetImageBuffer(buffer) else { continue }
        CVPixelBufferLockBaseAddress(pixels, .readOnly)
        let w = Double(CVPixelBufferGetWidth(pixels)), h = Double(CVPixelBufferGetHeight(pixels))
        let rowBytes = CVPixelBufferGetBytesPerRow(pixels)
        let base = CVPixelBufferGetBaseAddress(pixels)!.assumingMemoryBound(to: UInt8.self)
        func sample(x: ClosedRange<Double>, y: ClosedRange<Double>, step: Int) -> [Int] {
            var values: [Int] = []
            for row in stride(from: Int(y.lowerBound * h), to: Int(y.upperBound * h), by: step) {
                for column in stride(from: Int(x.lowerBound * w), to: Int(x.upperBound * w), by: step) {
                    let i = row * rowBytes + column * 4
                    values.append((Int(base[i]) + 2 * Int(base[i + 1]) + Int(base[i + 2])) / 4)
                }
            }
            return values
        }
        // The popover sits under the menu bar on the right; captions are centred near the bottom.
        let app = sample(x: 0.40...0.87, y: 0.045...0.81, step: 4)
        let caption = sample(x: 0.36...0.64, y: 0.875...0.935, step: 3)
        CVPixelBufferUnlockBaseAddress(pixels, .readOnly)
        func change(_ a: [Int], _ b: [Int]) -> Double {
            b.isEmpty ? 0 : Double(zip(a, b).reduce(0) { $0 + abs($1.0 - $1.1) }) / Double(a.count)
        }
        frames.append(Frame(t: CMSampleBufferGetPresentationTimeStamp(buffer).seconds,
                            app: change(app, previousApp),
                            captionChange: change(caption, previousCaption),
                            captionLuma: Double(caption.reduce(0, +)) / Double(caption.count)))
        previousApp = app
        previousCaption = caption
    }
    guard reader.status == .completed else { throw reader.error ?? CocoaError(.fileReadCorruptFile) }
    return frames
}

let asset = AVURLAsset(url: inURL)
guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first else { fatalError("no video track") }
let duration = try await asset.load(.duration)
let total = duration.seconds
let videoEnd = total - cardSeconds
let frames = try analyse(videoTrack, of: asset)

enum Hit { case tick, pop, whoosh }

// UI actions: the app area changes far more than in the frames just before. Running animations
// (the search glow, springs) stay under the threshold.
var hits: [(t: Double, kind: Hit)] = []
for i in 10..<frames.count where frames[i].t > cardSeconds + 0.1 && frames[i].t < videoEnd {
    let recent = frames[(i - 10)..<i].map(\.app).sorted()
    let baseline = recent[recent.count / 2]
    let rise = frames[i].app - baseline
    guard rise > 0.6, frames[i - 1].app <= baseline + 0.6 else { continue }
    if let last = hits.last, frames[i].t - last.t < 0.09 { continue }
    hits.append((frames[i].t, rise > 50 ? .whoosh : rise > 5 ? .pop : .tick))
}

// New captions: a burst of change in the caption area with a (dark) caption pill on screen a
// second later. A caption that only fades out leaves the light backdrop behind.
func captionLuma(at t: Double) -> Double { frames.first { $0.t >= t }?.captionLuma ?? 255 }
var captionStarts: [Double] = []
var lastBurst = -9.0
for frame in frames where frame.captionChange > 2 {
    if frame.t - lastBurst > 0.6, frame.t > cardSeconds, frame.t < videoEnd, captionLuma(at: frame.t + 1) < 130 {
        captionStarts.append(frame.t)
    }
    lastBurst = frame.t
}
print(String(format: "video %.1f s: %d captions, %d clicks, %d ticks, %d whooshes", total, captionStarts.count,
             hits.filter { $0.kind == .pop }.count, hits.filter { $0.kind == .tick }.count,
             hits.filter { $0.kind == .whoosh }.count))

// MARK: - Synthesis

let count = Int(total * rate)
var left = [Float](repeating: 0, count: count)
var right = [Float](repeating: 0, count: count)
var padLeft = left, padRight = left // low-passed before mixing
var sendLeft = left, sendRight = left // fed to the echo

func frequency(_ midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }
var seed: UInt64 = 0x2545F4914F6CDD1D
func noise() -> Double { // deterministic, so every run sounds the same
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return Double(Int64(bitPattern: seed >> 11) % 2_000_000) / 1_000_000 - 1
}

/// Calls `body(i, t)` for each sample from `start` for `length` seconds, t = seconds since start.
func render(from start: Double, length: Double, _ body: (Int, Double) -> Void) {
    let first = max(0, Int(start * rate))
    let last = min(count, Int((start + length) * rate))
    guard first < last else { return }
    for i in first..<last { body(i, Double(i) / rate - start) }
}

// D major: I, vi, IV, V. Pad voicings stay close together; the bass carries the root.
let chords: [(pad: [Int], bass: Int)] = [
    ([54, 57, 61, 64], 38), // Dmaj9
    ([54, 57, 61, 62], 35), // Bm(add9)
    ([55, 59, 62, 66], 43), // Gmaj7
    ([52, 57, 61, 64], 45), // A
]
// The title card is I, each caption moves one chord on, and the end card resolves to I.
let starts = [0.0] + captionStarts + [videoEnd]
func chordIndex(at t: Double) -> Int {
    if t >= videoEnd { return 0 }
    return (starts.lastIndex { $0 <= t } ?? 0) % chords.count
}

for (index, start) in starts.enumerated() {
    let chord = chords[index == starts.count - 1 ? 0 : index % chords.count]
    let end = index + 1 < starts.count ? starts[index + 1] : total
    let release = 1.2
    func envelope(_ t: Double, attack: Double) -> Double {
        let rise = min(1, t / attack)
        let fall = start + t < end ? 1 : max(0, 1 - (start + t - end) / release)
        return rise * fall
    }
    for note in chord.pad {
        let f = frequency(note)
        render(from: start, length: end - start + release) { i, t in
            let e = envelope(t, attack: 0.8) * 0.035
            var l = 0.0, r = 0.0
            for harmonic in 1...5 { // soft saw, slightly detuned between the ears
                let a = 1 / pow(Double(harmonic), 1.6)
                l += a * sin(2 * .pi * f * 1.0012 * Double(harmonic) * t)
                r += a * sin(2 * .pi * f * 0.9988 * Double(harmonic) * t)
            }
            padLeft[i] += Float(l * e)
            padRight[i] += Float(r * e)
        }
    }
    let f = frequency(chord.bass)
    render(from: start, length: end - start + release) { i, t in
        let s = Float((sin(2 * .pi * f * t) + 0.25 * sin(4 * .pi * f * t)) * envelope(t, attack: 0.3) * 0.15)
        left[i] += s
        right[i] += s
    }
}

// Soften the pad with a one-pole low-pass, then mix it in.
let padCoefficient = Float(1 - exp(-2 * .pi * 2200 / rate))
var padStateLeft: Float = 0, padStateRight: Float = 0
for i in 0..<count {
    padStateLeft += padCoefficient * (padLeft[i] - padStateLeft)
    padStateRight += padCoefficient * (padRight[i] - padStateRight)
    left[i] += padStateLeft
    right[i] += padStateRight
}

// A plucked arpeggio and a light shaker on 8th notes at 100 BPM while the app is on screen.
let step = 0.3
let pattern = [0, 1, 2, 3, 2, 1]
var beat = 0
while cardSeconds + Double(beat) * step < videoEnd {
    let start = cardSeconds + Double(beat) * step
    let note = chords[chordIndex(at: start)].pad[pattern[beat % pattern.count]] + 12
    let f = frequency(note)
    let gain = (beat % 2 == 0 ? 1.0 : 0.75) * 0.045
    let pan = beat % 2 == 0 ? 0.62 : 0.38
    render(from: start, length: 1.2) { i, t in
        let body = sin(2 * .pi * f * t) + 0.25 * sin(4 * .pi * f * t) * exp(-t / 0.1)
        let s = body * (1 - exp(-t / 0.004)) * exp(-t / 0.28) * gain
        left[i] += Float(s * pan); right[i] += Float(s * (1 - pan))
        sendLeft[i] += Float(s * pan); sendRight[i] += Float(s * (1 - pan))
    }
    if beat % 2 == 1 {
        var previous = 0.0
        render(from: start, length: 0.12) { i, t in
            let n = noise()
            let s = (n - previous) * exp(-t / 0.025) * 0.012 // high-passed noise
            previous = n
            left[i] += Float(s); right[i] += Float(s)
        }
    }
    beat += 1
}

// Two-note chimes for the title card (rising) and the end card (settling).
func chime(at time: Double, notes: [Int]) {
    for (n, note) in notes.enumerated() {
        let f = frequency(note)
        let partials: [(ratio: Double, amp: Double, decay: Double)] = [(1, 1, 1.6), (2, 0.4, 1.0), (2.76, 0.22, 0.6), (5.4, 0.08, 0.3)]
        render(from: time + Double(n) * 0.14, length: 3) { i, t in
            var s = 0.0
            for p in partials { s += p.amp * sin(2 * .pi * f * p.ratio * t) * exp(-t / p.decay) }
            s *= (1 - exp(-t / 0.003)) * 0.07
            left[i] += Float(s); right[i] += Float(s)
            sendLeft[i] += Float(s); sendRight[i] += Float(s)
        }
    }
}
chime(at: 0.15, notes: [81, 86])
chime(at: videoEnd + 0.05, notes: [86, 90])

// UI sounds.
for hit in hits {
    switch hit.kind {
    case .pop:
        let detune = 1 + noise() * 0.04
        var phase = 0.0
        render(from: hit.t, length: 0.25) { i, t in
            phase += 2 * .pi * (700 + 600 * exp(-t / 0.012)) * detune / rate
            var s = sin(phase) * exp(-t / 0.04) * (1 - exp(-t / 0.0015))
            if t < 0.003 { s += noise() * 0.3 }
            s *= 0.28
            left[i] += Float(s); right[i] += Float(s)
            sendLeft[i] += Float(s * 0.4); sendRight[i] += Float(s * 0.4)
        }
    case .tick:
        render(from: hit.t, length: 0.08) { i, t in
            let s = sin(2 * .pi * 2000 * t) * exp(-t / 0.012) * (1 - exp(-t / 0.001)) * 0.14
            left[i] += Float(s); right[i] += Float(s)
        }
    case .whoosh:
        let length = 0.6
        var state = 0.0
        render(from: hit.t - 0.25, length: length) { i, t in
            let u = t / length
            let cutoff = 400 + 3600 * sin(.pi * u)
            state += (1 - exp(-2 * .pi * cutoff / rate)) * (noise() - state)
            let s = state * pow(sin(.pi * u), 2) * 0.5
            left[i] += Float(s * (1 - u)); right[i] += Float(s * u) // sweeps left to right
        }
    }
}

// Dotted-8th echo on the arpeggio, chimes and clicks, darkened on each repeat.
let delay = Int(0.45 * rate)
let feedback: Float = 0.35, wet: Float = 0.3
let echoCoefficient = Float(1 - exp(-2 * .pi * 3000 / rate))
for (send, output) in [(sendLeft, 0), (sendRight, 1)] {
    var echo = [Float](repeating: 0, count: count)
    var state: Float = 0
    for i in delay..<count {
        state += echoCoefficient * (send[i - delay] + feedback * echo[i - delay] - state)
        echo[i] = state
    }
    for i in 0..<count {
        if output == 0 { left[i] += echo[i] * wet } else { right[i] += echo[i] * wet }
    }
}

// Master: fade in and out, set the level, and soft-limit the peaks.
var sumSquares = 0.0
for i in 0..<count {
    let t = Double(i) / rate
    let fade = Float(min(1, t / 0.6) * min(1, (total - t) / 2.0))
    left[i] *= fade; right[i] *= fade
    sumSquares += Double(left[i] * left[i] + right[i] * right[i])
}
let gain = Float(0.16 / sqrt(sumSquares / Double(2 * count))) // about -16 dBFS RMS
func limit(_ x: Float) -> Float {
    let threshold: Float = 0.8
    return abs(x) < threshold ? x : (x < 0 ? -1 : 1) * (threshold + 0.19 * tanh((abs(x) - threshold) / 0.19))
}
var peak: Float = 0
for i in 0..<count {
    left[i] = limit(left[i] * gain); right[i] = limit(right[i] * gain)
    peak = max(peak, abs(left[i]), abs(right[i]))
}
print(String(format: "audio peak %.1f dBFS", 20 * log10(Double(peak))))

// MARK: - Encode AAC and mux with the untouched video

let work = FileManager.default.temporaryDirectory.appendingPathComponent("clipboardtool-audio-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: work) }
let audioURL = work.appendingPathComponent("soundtrack.m4a")

do { // the file is finished when it goes out of scope
    let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
    buffer.frameLength = AVAudioFrameCount(count)
    left.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: count) }
    right.withUnsafeBufferPointer { buffer.floatChannelData![1].update(from: $0.baseAddress!, count: count) }
    let file = try AVAudioFile(forWriting: audioURL, settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: rate,
        AVNumberOfChannelsKey: 2,
        AVEncoderBitRateKey: 192_000,
    ], commonFormat: .pcmFormatFloat32, interleaved: false)
    try file.write(from: buffer)
}

let composition = AVMutableComposition()
let videoOut = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
try videoOut.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: videoTrack, at: .zero)
videoOut.preferredTransform = try await videoTrack.load(.preferredTransform)
let soundtrack = AVURLAsset(url: audioURL)
guard let audioTrack = try await soundtrack.loadTracks(withMediaType: .audio).first else { fatalError("no soundtrack") }
let audioOut = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
let audioDuration = CMTimeMinimum(duration, try await soundtrack.load(.duration))
try audioOut.insertTimeRange(CMTimeRange(start: .zero, duration: audioDuration), of: audioTrack, at: .zero)

try? FileManager.default.removeItem(at: outURL)
guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
    fatalError("no export session")
}
if #available(macOS 15, *) {
    try await export.export(to: outURL, as: .mp4)
} else {
    export.outputURL = outURL
    export.outputFileType = .mp4
    await export.export()
    if let error = export.error { throw error }
}
print("mp4 with sound: \(outURL.path)")
