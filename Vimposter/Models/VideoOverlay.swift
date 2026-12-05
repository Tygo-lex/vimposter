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

    enum ComposeError: LocalizedError {
        case message(String)
        var errorDescription: String? { switch self { case .message(let m): return m } }
    }

    /// `progress` en `completion` komen op de main thread.
    static func compose(source: URL, events: [WordEvent], recordingStart: Date, roundEnd: Date,
                        categoryName: String, progress: @escaping (Double) -> Void,
                        completion: @escaping (Result<URL, Error>) -> Void) {
        Task {
            let result: Result<URL, Error>
            do {
                let url = try await build(source: source, events: events, recordingStart: recordingStart,
                                          roundEnd: roundEnd, categoryName: categoryName, progress: progress)
                result = .success(url)
            } catch {
                result = .failure(error)
            }
            await MainActor.run { completion(result) }
        }
    }

    private static func build(source: URL, events: [WordEvent], recordingStart: Date, roundEnd: Date,
                              categoryName: String, progress: @escaping (Double) -> Void) async throws -> URL {
        let asset = AVURLAsset(url: source)
        guard let sourceVideo = try await asset.loadTracks(withMediaType: .video).first else {
            throw ComposeError.message("Geen videospoor in de opname.")
        }
        let videoRange = try await sourceVideo.load(.timeRange)
        let naturalSize = try await sourceVideo.load(.naturalSize)
        let transform = try await sourceVideo.load(.preferredTransform)
        let duration = videoRange.duration
        guard duration.seconds > 0.1 else { throw ComposeError.message("De opname is leeg.") }

        let composition = AVMutableComposition()
        let range = CMTimeRange(start: .zero, duration: duration)
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video,
                                                           preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw ComposeError.message("Kon de video niet bewerken.")
        }
        try videoTrack.insertTimeRange(videoRange, of: sourceVideo, at: .zero)
        if let sourceAudio = try await asset.loadTracks(withMediaType: .audio).first,
           let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            let audioRange = try await sourceAudio.load(.timeRange)
            let overlap = audioRange.intersection(videoRange)
            if overlap.duration.seconds > 0 {
                try? audioTrack.insertTimeRange(overlap, of: sourceAudio,
                                                at: CMTimeSubtract(overlap.start, videoRange.start))
            }
        }
        let offset = videoRange.start.seconds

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
            let start = max(0, event.shownAt.timeIntervalSince(recordingStart) - offset)
            let resultTime = event.resultAt.map { $0.timeIntervalSince(recordingStart) - offset }
            let endWord: Double
            if let resultTime { endWord = resultTime + flashDuration }
            else if index + 1 < events.count { endWord = events[index + 1].shownAt.timeIntervalSince(recordingStart) - offset }
            else { endWord = roundEnd.timeIntervalSince(recordingStart) - offset }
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

        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPreset1280x720) else {
            throw ComposeError.message("Exporteren niet mogelijk op dit toestel.")
        }
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("charades-overlay-\(UUID().uuidString).mp4")
        export.outputURL = output
        export.outputFileType = .mp4
        export.shouldOptimizeForNetworkUse = true
        export.videoComposition = videoComposition

        // Voortgang doorgeven en een tijdslimiet van 2 minuten.
        let started = Date()
        let poller = Timer(timeInterval: 0.3, repeats: true) { timer in
            progress(Double(export.progress))
            if Date().timeIntervalSince(started) > 120 {
                export.cancelExport()
                timer.invalidate()
            }
            if export.status != .exporting && export.status != .waiting && export.status != .unknown {
                timer.invalidate()
            }
        }
        await MainActor.run { RunLoop.main.add(poller, forMode: .common) }

        return try await withCheckedThrowingContinuation { continuation in
            export.exportAsynchronously {
                DispatchQueue.main.async { poller.invalidate() }
                switch export.status {
                case .completed:
                    continuation.resume(returning: output)
                case .cancelled:
                    continuation.resume(throwing: ComposeError.message("Overlay duurde te lang."))
                default:
                    continuation.resume(throwing: export.error ?? ComposeError.message("Overlay mislukt."))
                }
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

    /// Afgeronde achtergrond met gecentreerde tekst. Lange teksten worden kleiner gemaakt
    /// tot ze op één regel passen, en pas daarna over twee regels verdeeld.
    private static func textBox(text: String, fontSize: CGFloat, weight: UIFont.Weight,
                                background: UIColor, maxWidth: CGFloat) -> CALayer {
        let padH = fontSize * 0.6
        let available = maxWidth - padH * 2

        func attributed(_ size: CGFloat) -> NSAttributedString {
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            style.lineBreakMode = .byWordWrapping
            return NSAttributedString(string: text, attributes: [
                .font: UIFont.systemFont(ofSize: size, weight: weight),
                .foregroundColor: UIColor.white,
                .paragraphStyle: style
            ])
        }

        // Verkleinen tot het op één regel past. Losse woorden altijd op één regel;
        // alleen echt lange tekst met meerdere woorden mag over meerdere regels.
        let mayWrap = text.fittingLineLimit > 1
        let minimum = mayWrap ? fontSize * 0.6 : fontSize * 0.1
        var size = fontSize
        var single = attributed(size).size()
        while single.width > available && size > minimum {
            size *= 0.94
            single = attributed(size).size()
        }
        let string = attributed(size)
        var textSize: CGSize
        if single.width <= available {
            textSize = single
        } else {
            textSize = string.boundingRect(with: CGSize(width: available, height: .greatestFiniteMagnitude),
                                           options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).size
        }
        textSize = CGSize(width: ceil(min(textSize.width, available)) + 2, height: ceil(textSize.height) + 2)
        let padV = size * 0.3

        let box = CALayer()
        box.bounds = CGRect(x: 0, y: 0, width: textSize.width + padH * 2, height: textSize.height + padV * 2)
        box.backgroundColor = background.cgColor
        box.cornerRadius = min(box.bounds.height / 2.4, size)

        let label = CATextLayer()
        label.string = string
        label.alignmentMode = .center
        label.isWrapped = true
        label.truncationMode = .none
        label.contentsScale = 2
        label.frame = CGRect(x: padH, y: padV, width: textSize.width, height: textSize.height)
        box.addSublayer(label)
        return box
    }
}
