import SwiftUI
import AVFoundation

struct CameraView: View {
    @StateObject private var viewModel = CameraViewModel()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    var pile: WoodPile
    var onSnapshotSaved: ((Snapshot) -> Void)?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch viewModel.state {
            case .idle, .capturing:
                cameraPreview
            case .processing:
                processingView
            case .reviewing(let result, let image):
                SnapshotReviewView(
                    result: result,
                    image: image,
                    pile: pile,
                    onSave: { snapshot in
                        onSnapshotSaved?(snapshot)
                        dismiss()
                    },
                    onRetake: { viewModel.reset() }
                )
            case .offline(let image):
                SnapshotReviewView(
                    result: nil,
                    image: image,
                    pile: pile,
                    onSave: { snapshot in
                        onSnapshotSaved?(snapshot)
                        dismiss()
                    },
                    onRetake: { viewModel.reset() }
                )
            case .failed(let msg):
                failedView(msg)
            }

            if viewModel.cameraPermissionDenied {
                permissionDeniedView
            }
        }
        .navigationBarHidden(true)
        .task { await viewModel.setupSession() }
        .onDisappear { viewModel.stopSession() }
    }

    // MARK: - Camera preview with framing guide
    private var cameraPreview: some View {
        ZStack {
            CameraPreviewRepresentable(session: viewModel.session)
                .ignoresSafeArea()

            // Framing guide overlay
            GeometryReader { geo in
                let w = geo.size.width * 0.85
                let h = geo.size.height * 0.6
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.7), lineWidth: 2)
                    .frame(width: w, height: h)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.42)
            }

            VStack {
                // Close button
                HStack {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding(12)
                            .background(Color.black.opacity(0.5), in: Circle())
                    }
                    .padding(.leading, 20)
                    Spacer()
                }
                .padding(.top, 60)

                Text("Fit your full pile in the frame")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.vertical, 6)
                    .padding(.horizontal, 16)
                    .background(Color.black.opacity(0.5), in: Capsule())

                Spacer()

                // Shutter button
                Button(action: {
                    Task { await viewModel.capture() }
                }) {
                    ZStack {
                        Circle()
                            .fill(.white)
                            .frame(width: 72, height: 72)
                        Circle()
                            .stroke(.white, lineWidth: 4)
                            .frame(width: 84, height: 84)
                    }
                }
                .disabled(viewModel.state != .idle)
                .opacity(viewModel.state == .capturing ? 0.5 : 1.0)
                .padding(.bottom, 50)
            }
        }
    }

    private var processingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
                .tint(.white)
            Text("Counting your logs…")
                .foregroundColor(.white)
                .font(.headline)
        }
    }

    private func failedView(_ message: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundColor(.orange)
            Text(message)
                .foregroundColor(.white)
            Button("Try Again") { viewModel.reset() }
                .buttonStyle(.borderedProminent)
            Button("Cancel") { dismiss() }
                .foregroundColor(.white.opacity(0.7))
        }
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.slash")
                .font(.largeTitle)
                .foregroundColor(.white)
            Text("Camera access is required to photograph your woodpile.")
                .multilineTextAlignment(.center)
                .foregroundColor(.white)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .background(Color.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 16))
        .padding()
    }
}

// MARK: - AVFoundation UIViewRepresentable
struct CameraPreviewRepresentable: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> CameraPreviewView {
        let view = CameraPreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: CameraPreviewView, context: Context) {
        uiView.previewLayer.session = session
    }
}

class CameraPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}
