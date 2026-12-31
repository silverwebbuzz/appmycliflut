// Joins the layers from capture_test.dart into a 1920x1080 video.
//   swift tool/store_listing/make_video.swift build/store_listing store_listing
import AVFoundation
import CoreGraphics
import ImageIO

let parts = CommandLine.arguments[1], out = CommandLine.arguments[2]
let W = 1920, H = 1080, fps = 30.0

func image(_ name: String) -> CGImage {
  let url = URL(fileURLWithPath: "\(parts)/v_\(name).png") as CFURL
  guard let s = CGImageSourceCreateWithURL(url, nil),
    let i = CGImageSourceCreateImageAtIndex(s, 0, nil) else { fatalError("missing \(name)") }
  return i
}

struct Scene { let words: String; let phones: [String]; let each: Double }
let scenes = [
  Scene(words: "words_find", phones: ["doctors", "doctor"], each: 2.6),
  Scene(words: "words_book", phones: ["book", "book_slot", "booked"], each: 2.0),
  Scene(words: "words_queue", phones: ["queue3", "queue2", "queue1"], each: 1.7),
  Scene(words: "words_records", phones: ["records"], each: 4.2),
  Scene(words: "words_family", phones: ["more"], each: 4.2),
]
let intro = 3.0, outro = 4.0, fade = 0.45

func ease(_ x: Double) -> Double { let t = min(max(x, 0), 1); return t * t * (3 - 2 * t) }

let bg = image("bg"), logo = image("logo"), end = image("end")
var cache: [String: CGImage] = [:]
func layer(_ n: String) -> CGImage {
  if let c = cache[n] { return c }
  let i = image(n); cache[n] = i; return i
}

func paint(_ c: CGContext, _ i: CGImage, _ alpha: Double, dx: Double = 0, dy: Double = 0) {
  if alpha <= 0 { return }
  c.setAlpha(alpha)
  c.draw(i, in: CGRect(x: dx, y: -dy, width: Double(W), height: Double(H)))
}

let starts = scenes.reduce(into: [intro]) { $0.append($0.last! + Double($1.phones.count) * $1.each) }
let total = starts.last! + outro

func frame(_ c: CGContext, _ t: Double) {
  paint(c, bg, 1)
  if t < intro {
    paint(c, logo, min(ease(t / 0.7), ease((intro - t) / fade)), dy: 24 * (1 - ease(t / 0.9)))
  } else if t >= starts.last! {
    paint(c, end, ease((t - starts.last!) / 0.7))
  } else {
    let n = starts.lastIndex { $0 <= t }!, s = scenes[n], u = t - starts[n]
    let length = Double(s.phones.count) * s.each
    let inOut = min(ease(u / fade), ease((length - u) / fade))
    paint(c, layer(s.words), inOut, dx: -50 * (1 - ease(u / 0.7)))
    let k = min(Int(u / s.each), s.phones.count - 1), v = u - Double(k) * s.each
    let rise = 80 * (1 - ease(u / 0.7))
    // The old screen stays underneath while the next one fades in over it.
    if k > 0 && v < 0.35 { paint(c, layer("phone_" + s.phones[k - 1]), inOut, dy: rise) }
    paint(c, layer("phone_" + s.phones[k]), k == 0 ? inOut : min(inOut, ease(v / 0.35)), dy: rise)
  }
}

let url = URL(fileURLWithPath: "\(out)/eclinicpro_promo_1080p.mp4")
try? FileManager.default.removeItem(at: url)
let writer = try! AVAssetWriter(outputURL: url, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
  AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
  AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000],
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
  kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
  kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
])
writer.add(input)
guard writer.startWriting() else { fatalError("\(writer.error!)") }
writer.startSession(atSourceTime: .zero)
for f in 0..<Int(total * fps) {
  autoreleasepool {
    while !input.isReadyForMoreMediaData { usleep(2000) }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    CVPixelBufferLockBaseAddress(pb!, [])
    let c = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: W, height: H, bitsPerComponent: 8,
      bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    frame(c, Double(f) / fps)
    CVPixelBufferUnlockBaseAddress(pb!, [])
    adaptor.append(pb!, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: CMTimeScale(fps)))
  }
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
print(writer.status == .completed ? "video: \(total) seconds" : "failed: \(String(describing: writer.error))")
