import AVFoundation
import SwiftUI
import SwiftData

enum CameraState {
    case idle
    case capturing
    case processing
    case reviewing(VisionResult, UIImage)
    case offline(UIImage)
    case failed(String)
}

@MainActor
class CameraViewModel: NSObject, ObservableObject {
    @Published var state: CameraState = .idle
    @Published var cameraPermissionDenied = false

    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private var capturedImageContinuation: CheckedContinuation<UIImage, Error>?

    override init() {
        super.init()
    }

    func setupSession() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            await configureSession()
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted {
                await configureSession()
            } else {
                cameraPermissionDenied = true
            }
        default:
            cameraPermissionDenied = true
        }
    }

    private func configureSession() async {
        await Task.detached(priority: .userInitiated) {
            self.session.beginConfiguration()
            self.session.sessionPreset = .photo

            guard let camera = AVCaptureDevice.default(
                .builtInWideAngleCamera, for: .video, position: .back
            ),
            let input = try? AVCaptureDeviceInput(device: camera),
            self.session.canAddInput(input) else {
                self.session.commitConfiguration()
                return
            }

            self.session.addInput(input)

            if self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }

            self.session.commitConfiguration()
            self.session.startRunning()
        }.value
    }

    func stopSession() {
        Task.detached { self.session.stopRunning() }
    }

    func capture() async {
        guard session.isRunning else { return }
        state = .capturing

        let image: UIImage
        do {
            image = try await capturePhoto()
        } catch {
            state = .failed("Camera capture failed")
            return
        }

        state = .processing

        do {
            let result = try await VisionService.shared.analyzeImage(image)
            state = .reviewing(result, image)
        } catch VisionError.offline {
            state = .offline(image)
        } catch {
            // Other network errors → offline fallback
            state = .offline(image)
        }
    }

    private func capturePhoto() async throws -> UIImage {
        return try await withCheckedThrowingContinuation { continuation in
            self.capturedImageContinuation = continuation
            let settings = AVCapturePhotoSettings()
            settings.flashMode = .auto
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func reset() {
        state = .idle
    }
}

extension CameraViewModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            capturedImageContinuation?.resume(throwing: error)
            capturedImageContinuation = nil
            return
        }
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            capturedImageContinuation?.resume(throwing: VisionError.invalidResponse)
            capturedImageContinuation = nil
            return
        }
        capturedImageContinuation?.resume(returning: image)
        capturedImageContinuation = nil
    }
}
