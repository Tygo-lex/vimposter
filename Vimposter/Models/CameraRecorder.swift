import AVFoundation
import Photos
import UIKit

/// Neemt de ronde op met de voorcamera (die kijkt naar de spelers die uitbeelden).
final class CameraRecorder: NSObject, AVCaptureFileOutputRecordingDelegate {
    enum State: Equatable { case idle, ready, recording, finished(URL), failed(String) }

    private let session = AVCaptureSession()
    private let output = AVCaptureMovieFileOutput()
    private let queue = DispatchQueue(label: "nl.websignaal.vimposter.camera")
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var configured = false
    private var awaitingFinish = false
    private var currentURL: URL?

    /// Wordt op de main thread aangeroepen.
    var onStateChange: ((State) -> Void)?
    /// Moment waarop de opname echt begon (main thread).
    var onRecordingStarted: ((Date) -> Void)?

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
        session.sessionPreset = .high
        defer { session.commitConfiguration() }

        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let videoInput = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(videoInput) else {
            publish(.failed("Camera niet beschikbaar."))
            return
        }
        session.addInput(videoInput)

        if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
           let mic = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
        }

        guard session.canAddOutput(output) else {
            publish(.failed("Opnemen niet mogelijk."))
            return
        }
        session.addOutput(output)
        rotationCoordinator = AVCaptureDevice.RotationCoordinator(device: camera, previewLayer: nil)
        configured = true
    }

    /// Rotatiehoek voor de opname op basis van de schermstand (moet op de main thread).
    static func rotationAngle(for orientation: UIInterfaceOrientation) -> CGFloat {
        switch orientation {
        case .landscapeRight: return 0
        case .landscapeLeft: return 180
        case .portraitUpsideDown: return 270
        default: return 90
        }
    }

    /// Start de opname. Geef de huidige schermstand mee zodat het filmpje dezelfde kant op staat.
    func start(interfaceOrientation: UIInterfaceOrientation) {
        let wanted = Self.rotationAngle(for: interfaceOrientation)
        queue.async { [weak self] in
            guard let self, self.configured, !self.output.isRecording else { return }
            if let connection = self.output.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(wanted) {
                    connection.videoRotationAngle = wanted
                } else if let angle = self.rotationCoordinator?.videoRotationAngleForHorizonLevelCapture,
                          connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = false
                }
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("charades-\(UUID().uuidString).mov")
            self.currentURL = url
            self.output.startRecording(to: url, recordingDelegate: self)
            self.publish(.recording)
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            guard self.output.isRecording else {
                // Opname is nooit echt begonnen.
                if self.currentURL != nil { self.publish(.failed("De opname is niet gestart.")) }
                self.currentURL = nil
                return
            }
            self.awaitingFinish = true
            self.output.stopRecording()
            // Vangnet: als het systeem niet binnen 8 seconden meldt dat de opname klaar is.
            self.queue.asyncAfter(deadline: .now() + 8) { [weak self] in
                guard let self, self.awaitingFinish else { return }
                self.awaitingFinish = false
                if let url = self.currentURL, FileManager.default.fileExists(atPath: url.path) {
                    self.publish(.finished(url))
                } else {
                    self.publish(.failed("Opname stopte niet goed."))
                }
            }
        }
    }

    func shutdown() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.output.isRecording { self.output.stopRecording() }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        let now = Date()
        DispatchQueue.main.async { [weak self] in self?.onRecordingStarted?(now) }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection], error: Error?) {
        queue.async { [weak self] in
            guard let self, self.awaitingFinish else { return }
            self.awaitingFinish = false
            let success = (error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? (error == nil)
            if success || FileManager.default.fileExists(atPath: outputFileURL.path) {
                self.publish(.finished(outputFileURL))
            } else {
                self.publish(.failed("Opname mislukt: \(error?.localizedDescription ?? "onbekende fout")"))
            }
        }
    }

    private func publish(_ state: State) {
        DispatchQueue.main.async { [weak self] in self?.onStateChange?(state) }
    }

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
