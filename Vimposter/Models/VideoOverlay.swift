import AVFoundation
import UIKit
import QuartzCore

/// Eén woord in de ronde, met tijden ten opzichte van de wandklok.
struct WordEvent {
    let word: String
    let shownAt: Date
    var resultAt: Date?
    var correct: Bool?
}

/// Brandt de woorden (en goed/pas) als overlay in het opgenomen filmpje.
enum VideoOverlayComposer {
    static let flashDuration: Double = 0.7

    static func compose(source: URL, events: [WordEvent], recordingStart: Date, roundEnd: Date,
                        categoryName: String, completion: @escaping (URL?) -> Void) {
        Task {
            let result = try? await build(source: source, events: events, recordingStart: recordingStart,
                                          roundEnd: roundEnd, categoryName: categoryName)
            await MainActor.run { completion(result) }
        }
    }

    private static func build(source: URL, events: [WordEvent], recordingStart: Date, roundEnd: Date,
                              categoryName: String) async throws -> URL? {
        let asset = AVURLAsset(url: source)
        guard let sourceVideo = try await asset.loadTracks(withMediaType: .video).first else { return nil }
        let duration = try await asset.load(.duration)
        let naturalSize = try await sourceVideo.load(.naturalSize)
        let transform = try await sourceVideo.load(.preferredTransform)

        let composition = AVMutableComposition()
        let range = CMTimeRange(start: .zero, duration: duration)
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video,
                                                           preferredTrackID: kCMPersistentTrackID_Invalid) else { return nil }
        try videoTrack.insertTimeRange(range, of: sourceVideo, at: .zero)
        if let sourceAudio = try await asset.loadTracks(withMediaType: .audio).first,
           let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            try? audioTrack.insertTimeRange(range, of: sourceAudio, at: .zero)
        }

        // Rotatie uit de opname netjes toepassen.
        let rotated = CGRect(origin: .zero, size: naturalSize).applying(transform)
        let renderSize = CGSize(width: abs(rotated.width), height: abs(rotated.height))
        let fixedTransform = transform.concatenating(CGAffineTransform(translationX: -rotated.minX, y: -rotated.minY))

        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
        layerInstruction.setTransform(fixedTransform, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = range
        instruction.layerInstructions = [layerInstruction]

        // Lagen
        let parent = CALayer()
        parent.frame = CGRect(origin: .zero, size: renderSize)
        parent.isGeometryFlipped = true
        let videoLayer = CALayer()
        videoLayer.frame = parent.frame
        parent.addSublayer(videoLayer)

        let h = renderSize.height
        let w = renderSize.width
        let total = duration.seconds

        // Vaste onderbalk met pakketnaam
        let tag = textBox(text: "🎭 Vimposter · \(categoryName)", fontSize: h * 0.04, weight: .bold,
                          background: UIColor(white: 0, alpha: 0.45), maxWidth: w * 0.8)
        tag.position = CGPoint(x: w / 2, y: h - tag.bounds.height / 2 - h * 0.04)
        parent.addSublayer(tag)

        for (index, event) in events.enumerated() {
            let start = max(0, event.shownAt.timeIntervalSince(recordingStart))
            let resultTime = event.resultAt.map { $0.timeIntervalSince(recordingStart) }
            let endWord: Double
            if let resultTime { endWord = resultTime + flashDuration }
            else if index + 1 < events.count { endWord = events[index + 1].shownAt.timeIntervalSince(recordingStart) }
            else { endWord = roundEnd.timeIntervalSince(recordingStart) }
            let end = min(total, endWord)
            guard end > start else { continue }

            // Het woord bovenin
            let wordBox = textBox(text: event.word, fontSize: h * 0.1, weight: .heavy,
                                  background: UIColor(red: 0.49, green: 0.18, blue: 0.88, alpha: 0.88), maxWidth: w * 0.9)
            wordBox.position = CGPoint(x: w / 2, y: h * 0.06 + wordBox.bounds.height / 2)
            show(wordBox, from: start, to: end)
            parent.addSublayer(wordBox)

            // Goed of pas
            if let resultTime, let correct = event.correct {
                let badge = textBox(text: correct ? "✓ GOED!" : "↺ PAS", fontSize: h * 0.08, weight: .heavy,
                                    background: correct ? UIColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 0.95)
                                                        : UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 0.95),
                                    maxWidth: w * 0.6)
                badge.position = CGPoint(x: w / 2, y: wordBox.position.y + wordBox.bounds.height / 2 + h * 0.03 + badge.bounds.height / 2)
                show(badge, from: max(0, resultTime), to: min(total, resultTime + flashDuration))
                parent.addSublayer(badge)
            }
        }

        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.instructions = [instruction]
        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: videoLayer, in: parent)

        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else { return nil }
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("charades-overlay-\(UUID().uuidString).mov")
        export.outputURL = output
        export.outputFileType = .mov
        export.videoComposition = videoComposition

        return await withCheckedContinuation { continuation in
            export.exportAsynchronously {
                continuation.resume(returning: export.status == .completed ? output : nil)
            }
        }
    }

    /// Laag alleen zichtbaar tussen `from` en `to` seconden.
    private static func show(_ layer: CALayer, from: Double, to: Double) {
        layer.opacity = 0
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 1
        animation.toValue = 1
        animation.beginTime = AVCoreAnimationBeginTimeAtZero + from
        animation.duration = max(0.05, to - from)
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: "visible")
    }

    /// Afgeronde achtergrond met gecentreerde tekst.
    private static func textBox(text: String, fontSize: CGFloat, weight: UIFont.Weight,
                                background: UIColor, maxWidth: CGFloat) -> CALayer {
        let font = UIFont.systemFont(ofSize: fontSize, weight: weight)
        let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: UIColor.white])
        let padH = fontSize * 0.6
        let padV = fontSize * 0.3
        var textSize = attributed.boundingRect(with: CGSize(width: maxWidth - padH * 2, height: .greatestFiniteMagnitude),
                                               options: [.usesLineFragmentOrigin], context: nil).size
        textSize = CGSize(width: ceil(textSize.width), height: ceil(textSize.height))

        let box = CALayer()
        box.bounds = CGRect(x: 0, y: 0, width: textSize.width + padH * 2, height: textSize.height + padV * 2)
        box.backgroundColor = background.cgColor
        box.cornerRadius = box.bounds.height / 2.4

        let label = CATextLayer()
        label.string = attributed
        label.alignmentMode = .center
        label.isWrapped = true
        label.contentsScale = 2
        label.frame = CGRect(x: padH, y: padV, width: textSize.width, height: textSize.height)
        box.addSublayer(label)
        return box
    }
}
