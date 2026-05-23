import SwiftUI
import AVFoundation
import PhotosUI

// MARK: - CameraView

struct CameraView: View {
    @Environment(CookingViewModel.self) private var viewModel

    @State private var session = AVCaptureSession()
    @State private var photoOutput = AVCapturePhotoOutput()
    @State private var navigateToIngredients = false

    @State private var cameraPermissionDenied = false
    @State private var isCapturing = false
    @State private var photoPickerItem: PhotosPickerItem?

    // Retained across captures so ARC doesn't release before the async callback.
    @State private var captureDelegate: PhotoCaptureDelegate?

    // True when running in Simulator (no real camera hardware)
    private var isSimulator: Bool {
#if targetEnvironment(simulator)
        return true
#else
        return false
#endif
    }

    var body: some View {
        ZStack {
            // Black background so UI is always visible, even with no camera feed.
            Color.black.ignoresSafeArea()

            // Live preview (no-op on Simulator).
            CameraPreviewView(session: session)
                .ignoresSafeArea()

            // Dimming overlay while analysing.
            if viewModel.isAnalyzing {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
            }

            VStack {
                Spacer()

                // Simulator hint
                if isSimulator {
                    Text("Simulator — use the photo picker below")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.bottom, 8)
                }

                // Capture / pick row
                HStack(spacing: 36) {
                    Spacer()

                    // Camera shutter button (hidden on Simulator)
                    if !isSimulator {
                        Button { capturePhoto() } label: {
                            ZStack {
                                Circle().fill(Color.white).frame(width: 72, height: 72)
                                Circle().stroke(Color.white.opacity(0.6), lineWidth: 4).frame(width: 82, height: 82)
                            }
                        }
                        .disabled(viewModel.isAnalyzing || isCapturing)
                        .opacity((viewModel.isAnalyzing || isCapturing) ? 0.5 : 1)
                    }

                    // Photo library picker (always visible; primary on Simulator)
                    PhotosPicker(selection: $photoPickerItem, matching: .images) {
                        ZStack {
                            Circle()
                                .fill(isSimulator ? Color.white : Color.white.opacity(0.25))
                                .frame(width: isSimulator ? 72 : 52, height: isSimulator ? 72 : 52)
                            Image(systemName: "photo.on.rectangle")
                                .font(.system(size: isSimulator ? 28 : 22))
                                .foregroundStyle(isSimulator ? Color.black : Color.white)
                        }
                    }
                    .disabled(viewModel.isAnalyzing)

                    Spacer()
                }
                .padding(.bottom, 48)
            }

            // Analysis progress overlay.
            if viewModel.isAnalyzing {
                VStack(spacing: 12) {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .scaleEffect(1.4)
                        .tint(.white)
                    Text("Analysing…")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                }
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .navigationTitle("Camera")
        .navigationBarTitleDisplayMode(.inline)
        // Handle photo picked from library
        .onChange(of: photoPickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await viewModel.analyzePhoto(image)
                }
                photoPickerItem = nil
            }
        }
        // Navigate to IngredientsView once ingredients appear.
        .navigationDestination(isPresented: $navigateToIngredients) {
            IngredientsView()
        }
        .onChange(of: viewModel.ingredients) { _, newValue in
            if !newValue.isEmpty {
                navigateToIngredients = true
            }
        }
        // Error alert.
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("Retake", role: .cancel) {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        // Camera permission denied alert.
        .alert("Camera Access Required", isPresented: $cameraPermissionDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Please allow camera access in Settings so you can take a photo of your ingredients.")
        }
        .onAppear {
            requestCameraPermissionAndSetup()
        }
        .onDisappear {
            stopSession()
        }
    }

    // MARK: - Camera setup

    private func requestCameraPermissionAndSetup() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            setupSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        setupSession()
                    } else {
                        cameraPermissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            cameraPermissionDenied = true
        @unknown default:
            break
        }
    }

    private func setupSession() {
        guard !session.isRunning else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            session.beginConfiguration()
            session.sessionPreset = .photo

            guard
                let device = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                     for: .video,
                                                     position: .back),
                let input = try? AVCaptureDeviceInput(device: device),
                session.canAddInput(input)
            else {
                session.commitConfiguration()
                return
            }

            session.addInput(input)

            if session.canAddOutput(photoOutput) {
                session.addOutput(photoOutput)
            }

            session.commitConfiguration()
            session.startRunning()
        }
    }

    private func stopSession() {
        guard session.isRunning else { return }
        DispatchQueue.global(qos: .background).async {
            session.stopRunning()
        }
    }

    // MARK: - Capture

    private func capturePhoto() {
        guard !isCapturing, !viewModel.isAnalyzing else { return }
        isCapturing = true

        let settings = AVCapturePhotoSettings()
        settings.flashMode = .auto

        let delegate = PhotoCaptureDelegate { image in
            captureDelegate = nil
            isCapturing = false
            let compressed = image.jpegData(compressionQuality: 0.8)
                .flatMap { UIImage(data: $0) } ?? image
            Task { await viewModel.analyzePhoto(compressed) }
        }
        captureDelegate = delegate
        photoOutput.capturePhoto(with: settings, delegate: delegate)
    }
}

// MARK: - CameraPreviewView

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        // Session is passed by reference; nothing to update.
    }

    // UIView subclass that exposes its layer as AVCaptureVideoPreviewLayer.
    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

// MARK: - PhotoCaptureDelegate

final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    var onCapture: (UIImage) -> Void

    init(onCapture: @escaping (UIImage) -> Void) {
        self.onCapture = onCapture
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        guard
            error == nil,
            let data = photo.fileDataRepresentation(),
            let image = UIImage(data: data)
        else { return }

        DispatchQueue.main.async { self.onCapture(image) }
    }
}
