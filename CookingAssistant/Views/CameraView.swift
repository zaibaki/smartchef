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

    @State private var captureDelegate: PhotoCaptureDelegate?

    private var isSimulator: Bool {
#if targetEnvironment(simulator)
        return true
#else
        return false
#endif
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            CameraPreviewView(session: session)
                .ignoresSafeArea()
            
            // Minimalist Viewfinder
            viewfinderOverlay

            VStack {
                HStack {
                    Spacer()
                    PhotosPicker(selection: $photoPickerItem, matching: .images) {
                        Image(systemName: "photo.stack")
                            .font(.system(size: 22))
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .padding(.top, 16)
                    .padding(.trailing, 20)
                }
                
                Spacer()

                if isSimulator {
                    Text("Simulator — pick a photo")
                        .font(AppTheme.caption())
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(.bottom, 8)
                }

                // Shutter Row
                HStack {
                    Spacer()
                    if !isSimulator {
                        Button { capturePhoto() } label: {
                            ZStack {
                                Circle()
                                    .stroke(.white, lineWidth: 3)
                                    .frame(width: 76, height: 76)
                                Circle()
                                    .fill(.white)
                                    .frame(width: 62, height: 62)
                                    .opacity(isCapturing ? 0.5 : 1)
                            }
                        }
                        .disabled(viewModel.isAnalyzing || isCapturing)
                    } else {
                        // Picker button as primary in simulator
                        PhotosPicker(selection: $photoPickerItem, matching: .images) {
                            Text("Select Photo")
                                .font(AppTheme.body().weight(.medium))
                                .padding(.horizontal, 24)
                                .padding(.vertical, 12)
                                .background(.white, in: Capsule())
                                .foregroundStyle(.black)
                        }
                    }
                    Spacer()
                }
                .padding(.bottom, 60)
            }

            // Analysis Overlay
            if viewModel.isAnalyzing {
                ZStack {
                    Color.black.opacity(0.6).ignoresSafeArea()
                    VStack(spacing: 20) {
                        ProgressView()
                            .tint(.white)
                        Text("IDENTIFYING INGREDIENTS")
                            .font(AppTheme.caption(12).weight(.bold))
                            .kerning(2)
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .onChange(of: photoPickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    // Navigate immediately
                    navigateToIngredients = true
                    // Start analysis in background
                    await viewModel.analyzePhoto(image)
                }
                photoPickerItem = nil
            }
        }
        .navigationDestination(isPresented: $navigateToIngredients) {
            IngredientsView()
        }
        .alert("Camera Access Required", isPresented: $cameraPermissionDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Please allow camera access to identify ingredients.")
        }
        .onAppear { requestCameraPermissionAndSetup() }
        .onDisappear { stopSession() }
    }

    private var viewfinderOverlay: some View {
        ZStack {
            let size: CGFloat = 240
            let lineLength: CGFloat = 30
            let lineWidth: CGFloat = 2
            
            Path { p in
                // Top Left
                p.move(to: CGPoint(x: 0, y: lineLength))
                p.addLine(to: CGPoint(x: 0, y: 0))
                p.addLine(to: CGPoint(x: lineLength, y: 0))
                
                // Top Right
                p.move(to: CGPoint(x: size - lineLength, y: 0))
                p.addLine(to: CGPoint(x: size, y: 0))
                p.addLine(to: CGPoint(x: size, y: lineLength))
                
                // Bottom Left
                p.move(to: CGPoint(x: 0, y: size - lineLength))
                p.addLine(to: CGPoint(x: 0, y: size))
                p.addLine(to: CGPoint(x: lineLength, y: size))
                
                // Bottom Right
                p.move(to: CGPoint(x: size - lineLength, y: size))
                p.addLine(to: CGPoint(x: size, y: size))
                p.addLine(to: CGPoint(x: size, y: size - lineLength))
            }
            .stroke(Color.white.opacity(0.8), lineWidth: lineWidth)
            .frame(width: size, height: size)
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
            Task { 
                // Navigate immediately
                navigateToIngredients = true
                await viewModel.analyzePhoto(compressed)
            }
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
