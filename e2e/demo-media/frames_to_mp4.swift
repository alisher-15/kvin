// Builds loading.mp4 / unloading.mp4 (H.264, 1280x720, 10 fps) from frames/<kind>_NNN.png.
// Usage: swift e2e/demo-media/frames_to_mp4.swift   (macOS, AVFoundation; no ffmpeg needed)
import AVFoundation
import AppKit

let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
for kind in ["loading", "unloading"] {
  let frames = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("frames").path)
    .filter { $0.hasPrefix(kind + "_") }.sorted()
  let out = dir.appendingPathComponent("\(kind).mp4")
  try? FileManager.default.removeItem(at: out)
  let w = try AVAssetWriter(outputURL: out, fileType: .mp4)
  let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 1280, AVVideoHeightKey: 720,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 600_000]])
  let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: 1280,
    kCVPixelBufferHeightKey as String: 720])
  w.add(input); w.startWriting(); w.startSession(atSourceTime: .zero)
  for (i, name) in frames.enumerated() {
    // each picture is held for 4 frames: 40 pictures -> 16 s at 10 fps
    for r in 0..<4 {
      while !input.isReadyForMoreMediaData { usleep(1000) }
      let img = NSImage(contentsOf: dir.appendingPathComponent("frames/\(name)"))!
      var pb: CVPixelBuffer?
      CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
      CVPixelBufferLockBaseAddress(pb!, [])
      let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: 1280, height: 720, bitsPerComponent: 8,
                          bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
      var rect = CGRect(x: 0, y: 0, width: 1280, height: 720)
      ctx.draw(img.cgImage(forProposedRect: &rect, context: nil, hints: nil)!, in: rect)
      CVPixelBufferUnlockBaseAddress(pb!, [])
      ad.append(pb!, withPresentationTime: CMTime(value: Int64(i * 4 + r), timescale: 10))
    }
  }
  input.markAsFinished()
  let sem = DispatchSemaphore(value: 0)
  w.finishWriting { sem.signal() }
  sem.wait()
  print(kind, w.status == .completed ? "ok" : "failed \(String(describing: w.error))")
}
