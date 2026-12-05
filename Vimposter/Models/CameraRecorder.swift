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

    func start() {
        queue.async { [weak self] in
            guard let self, self.configured, !self.output.isRecording else { return }
            if let connection = self.output.connection(with: .video) {
                if let angle = self.rotationCoordinator?.videoRotationAngleForHorizonLevelCapture,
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
            self.output.startRecording(to: url, recordingDelegate: self)
            self.publish(.recording)
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self, self.output.isRecording else { return }
            self.output.stopRecording()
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
        let success = (error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? (error == nil)
        publish(success ? .finished(outputFileURL) : .failed("Opname mislukt."))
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
