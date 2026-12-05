import AVFoundation
import CoreImage
import Photos
import UIKit

/// Neemt de ronde op met de voorcamera (die kijkt naar de spelers die uitbeelden) en tekent
/// het woord en goed/pas direct tijdens het opnemen in het beeld. Daardoor is het filmpje
/// meteen klaar als de ronde voorbij is.
final class CameraRecorder: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    enum State: Equatable { case idle, ready, recording, finished(URL), failed(String) }

    private let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()
    /// Sessie-configuratie.
    private let queue = DispatchQueue(label: "nl.websignaal.vimposter.camera")
    /// Beeld- en geluidsframes en de writer; alles hierop om races te voorkomen.
    private let captureQueue = DispatchQueue(label: "nl.websignaal.vimposter.capture")
    private var configured = false

    // Alleen op captureQueue
    private var wantsRecording = false
    private var writer: AVAssetWriter?
    private var writerVideo: AVAssetWriterInput?
    private var writerAudio: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var outputURL: URL?
    private var overlayWord: String?
    private var overlayResult: Bool?
    private var overlayCategory = ""
    private var overlayImage: CIImage?
    private var overlayDirty = true
    private lazy var ciContext = CIContext(options: [.cacheIntermediates: false])

    /// Wordt op de main thread aangeroepen.
    var onStateChange: ((State) -> Void)?

    static var isAvailable: Bool {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil
    }

    static func requestPermissions(completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { video in
            AVCaptureDevice.requestAccess(for: .audio) { _ in
                DispatchQueue.main.async { completion(video) }
            }
        }
    }

    // MARK: Sessie

    func prepare() {
        queue.async { [weak self] in
            guard let self else { return }
            guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
                self.publish(.failed("Geen toegang tot de camera. Zet dit aan in Instellingen."))
                return
            }
            if !self.configured { self.configure() }
            guard self.configured else { return }
            if !self.session.isRunning { self.session.startRunning() }
            self.publish(.ready)
        }
    }

    private func configure() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        // We regelen de audiosessie zelf, zodat de spelgeluidjes blijven klinken en mee worden opgenomen.
        session.automaticallyConfiguresApplicationAudioSession = false
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }

        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let videoInput = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(videoInput) else {
            publish(.failed("Camera niet beschikbaar."))
            return
        }
        session.addInput(videoInput)

        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: captureQueue)
        guard session.canAddOutput(videoOutput) else {
            publish(.failed("Opnemen niet mogelijk."))
            return
        }
        session.addOutput(videoOutput)

        if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
           let mic = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
            audioOutput.setSampleBufferDelegate(self, queue: captureQueue)
            if session.canAddOutput(audioOutput) { session.addOutput(audioOutput) }
        }
        configured = true
    }

    /// Rotatiehoek op basis van de schermstand (bij Charades altijd liggend).
    static func rotationAngle(for orientation: UIInterfaceOrientation) -> CGFloat {
        switch orientation {
        case .landscapeRight: return 0
        case .landscapeLeft: return 180
        case .portraitUpsideDown: return 270
        default: return 90
        }
    }

    // MARK: Opnemen

    func start(interfaceOrientation: UIInterfaceOrientation, category: String) {
        let angle = Self.rotationAngle(for: interfaceOrientation)
        queue.async { [weak self] in
            guard let self, self.configured else { return }
            if let connection = self.videoOutput.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = false
                }
            }
            self.captureQueue.async {
                self.resetWriter()
                self.overlayCategory = category
                self.overlayDirty = true
                self.outputURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("charades-\(UUID().uuidString).mp4")
                self.wantsRecording = true
                self.publish(.recording)
            }
        }
    }

    /// Het woord en eventueel goed (true) of pas (false) dat in beeld komt.
    func setOverlay(word: String?, result: Bool?) {
        captureQueue.async { [weak self] in
            guard let self else { return }
            self.overlayWord = word
            self.overlayResult = result
            self.overlayDirty = true
        }
    }

    func stop() {
        captureQueue.async { [weak self] in
            guard let self, self.wantsRecording else { return }
            self.wantsRecording = false
            guard let writer = self.writer, writer.status == .writing, let url = self.outputURL else {
                self.resetWriter()
                self.publish(.failed("Er is niets opgenomen."))
                return
            }
            self.writerVideo?.markAsFinished()
            self.writerAudio?.markAsFinished()
            writer.finishWriting { [weak self] in
                guard let self else { return }
                if writer.status == .completed {
                    self.publish(.finished(url))
                } else {
                    self.publish(.failed("Opname mislukt: \(writer.error?.localizedDescription ?? "onbekende fout")"))
                }
                self.captureQueue.async { self.resetWriter() }
            }
        }
    }

    func shutdown() {
        stop()
        queue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    private func resetWriter() {
        writer = nil
        writerVideo = nil
        writerAudio = nil
        adaptor = nil
    }

    // MARK: Frames

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard wantsRecording else { return }
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

        if output === videoOutput {
            guard let source = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            if writer == nil { startWriter(width: CVPixelBufferGetWidth(source), height: CVPixelBufferGetHeight(source), at: time) }
            guard let writerVideo, writerVideo.isReadyForMoreMediaData, let adaptor,
                  let pool = adaptor.pixelBufferPool else { return }

            var image = CIImage(cvPixelBuffer: source)
            if overlayDirty {
                overlayImage = OverlayRenderer.image(size: image.extent.size, word: overlayWord,
                                                     result: overlayResult, category: overlayCategory)
                overlayDirty = false
            }
            if let overlayImage { image = overlayImage.composited(over: image) }

            var target: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
            guard let target else { return }
            ciContext.render(image, to: target)
            adaptor.append(target, withPresentationTime: time)
        } else if output === audioOutput {
            guard writer?.status == .writing, let writerAudio, writerAudio.isReadyForMoreMediaData else { return }
            writerAudio.append(sampleBuffer)
        }
    }

    private func startWriter(width: Int, height: Int, at time: CMTime) {
        guard let url = outputURL, let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return }
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 6_000_000]
        ]
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = true
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: videoInput, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ])
        guard writer.canAdd(videoInput) else { return }
        writer.add(videoInput)

        var audioInput: AVAssetWriterInput?
        if session.outputs.contains(audioOutput) {
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVNumberOfChannelsKey: 1,
                AVSampleRateKey: 44_100,
                AVEncoderBitRateKey: 96_000
            ])
            input.expectsMediaDataInRealTime = true
            if writer.canAdd(input) {
                writer.add(input)
                audioInput = input
            }
        }

        guard writer.startWriting() else {
            publish(.failed("Opnemen niet mogelijk: \(writer.error?.localizedDescription ?? "onbekende fout")"))
            wantsRecording = false
            return
        }
        writer.startSession(atSourceTime: time)
        self.writer = writer
        self.writerVideo = videoInput
        self.writerAudio = audioInput
        self.adaptor = adaptor
    }

    private func publish(_ state: State) {
        DispatchQueue.main.async { [weak self] in self?.onStateChange?(state) }
    }

    // MARK: Foto's

    static func saveToPhotos(_ url: URL, completion: @escaping (Bool) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { ok, _ in
                DispatchQueue.main.async { completion(ok) }
            }
        }
    }
}

/// Tekent de overlay (woord bovenin, goed/pas eronder, pakketnaam onderin) als doorzichtige afbeelding.
enum OverlayRenderer {
    static func image(size: CGSize, word: String?, result: Bool?, category: String) -> CIImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let h = size.height
        let w = size.width
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            var y = h * 0.06
            if let word, !word.isEmpty {
                let rect = drawBox(text: word, fontSize: h * 0.1, weight: .heavy,
                                   color: UIColor(red: 0.49, green: 0.18, blue: 0.88, alpha: 0.9),
                                   maxWidth: w * 0.9, centerX: w / 2, top: y)
                y = rect.maxY + h * 0.03
            }
            if let result {
                _ = drawBox(text: result ? "✓ GOED!" : "↺ PAS", fontSize: h * 0.08, weight: .heavy,
                            color: result ? UIColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 0.95)
                                          : UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 0.95),
                            maxWidth: w * 0.6, centerX: w / 2, top: y)
            }
            let tagSize = h * 0.04
            let tagHeight = tagSize * 1.9
            _ = drawBox(text: "🎭 Vimposter · \(category)", fontSize: tagSize, weight: .bold,
                        color: UIColor(white: 0, alpha: 0.45), maxWidth: w * 0.8,
                        centerX: w / 2, top: h - h * 0.04 - tagHeight)
        }
        guard let cg = rendered.cgImage else { return nil }
        return CIImage(cgImage: cg)
    }

    /// Afgeronde balk met tekst. Losse woorden altijd op één regel (kleiner gemaakt);
    /// alleen echt lange tekst met meerdere woorden mag over meerdere regels.
    @discardableResult
    private static func drawBox(text: String, fontSize: CGFloat, weight: UIFont.Weight, color: UIColor,
                                maxWidth: CGFloat, centerX: CGFloat, top: CGFloat) -> CGRect {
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
        let mayWrap = text.fittingLineLimit > 1
        let minimum = mayWrap ? fontSize * 0.6 : fontSize * 0.1
        var size = fontSize
        var single = attributed(size).size()
        while single.width > available && size > minimum {
            size *= 0.94
            single = attributed(size).size()
        }
        let string = attributed(size)
        var textSize = single.width <= available ? single
            : string.boundingRect(with: CGSize(width: available, height: .greatestFiniteMagnitude),
                                  options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).size
        textSize = CGSize(width: ceil(min(textSize.width, available)) + 2, height: ceil(textSize.height) + 2)
        let padV = size * 0.3
        let boxSize = CGSize(width: textSize.width + padH * 2, height: textSize.height + padV * 2)
        let box = CGRect(x: centerX - boxSize.width / 2, y: top, width: boxSize.width, height: boxSize.height)
        color.setFill()
        UIBezierPath(roundedRect: box, cornerRadius: min(box.height / 2.4, size)).fill()
        string.draw(with: CGRect(x: box.minX + padH, y: box.minY + padV, width: textSize.width, height: textSize.height),
                    options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        return box
    }
}
