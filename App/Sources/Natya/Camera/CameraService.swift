import AVFoundation
import AppKit
import SwiftUI
import Observation

/// Owns the capture session. Frames go to `onFrame` on a background queue;
/// the preview is an AVCaptureVideoPreviewLayer so drawing costs nothing.
@Observable
final class CameraService: NSObject {
    enum Status: Equatable { case idle, needsPermission, denied, noCamera, running }

    private(set) var status: Status = .idle
    private(set) var devices: [AVCaptureDevice] = []
    private(set) var currentDeviceID: String?
    /// Pixel size of the frames Vision sees (landscape, unmirrored).
    private(set) var frameSize = CGSize(width: 1280, height: 720)

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let output = AVCaptureVideoDataOutput()
    @ObservationIgnored private let sessionQueue = DispatchQueue(label: "natya.camera.session")
    @ObservationIgnored private let frameQueue = DispatchQueue(label: "natya.camera.frames", qos: .userInteractive)
    /// Called on the frame queue for every delivered frame.
    @ObservationIgnored var onFrame: ((CVPixelBuffer) -> Void)?

    var authorization: AVAuthorizationStatus { AVCaptureDevice.authorizationStatus(for: .video) }

    func refreshDevices() {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .continuityCamera, .external],
            mediaType: .video, position: .unspecified)
        devices = discovery.devices
    }

    /// Asks for permission if needed, then starts.
    func requestAndStart(preferredID: String? = nil) {
        switch authorization {
        case .authorized:
            start(preferredID: preferredID)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted { self.start(preferredID: preferredID) } else { self.status = .denied }
                }
            }
        default:
            status = .denied
        }
    }

    func start(preferredID: String? = nil) {
        guard authorization == .authorized else {
            status = authorization == .notDetermined ? .needsPermission : .denied
            return
        }
        refreshDevices()
        let device = devices.first(where: { $0.uniqueID == preferredID })
            ?? devices.first(where: { $0.deviceType == .builtInWideAngleCamera })
            ?? devices.first
        guard let device else { status = .noCamera; return }
        configure(device: device)
    }

    func select(deviceID: String) {
        guard let device = devices.first(where: { $0.uniqueID == deviceID }) else { return }
        configure(device: device)
    }

    func stop() {
        sessionQueue.async { self.session.stopRunning() }
    }

    private func configure(device: AVCaptureDevice) {
        sessionQueue.async { [self] in
            session.beginConfiguration()
            session.inputs.forEach { session.removeInput($0) }
            if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
            do {
                let input = try AVCaptureDeviceInput(device: device)
                if session.canAddInput(input) { session.addInput(input) }
            } catch {
                session.commitConfiguration()
                DispatchQueue.main.async { self.status = .noCamera }
                return
            }
            if !session.outputs.contains(output) {
                output.alwaysDiscardsLateVideoFrames = true
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                output.setSampleBufferDelegate(self, queue: frameQueue)
                if session.canAddOutput(output) { session.addOutput(output) }
            }
            session.commitConfiguration()
            if !session.isRunning { session.startRunning() }
            let dims = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
            DispatchQueue.main.async {
                self.currentDeviceID = device.uniqueID
                self.frameSize = CGSize(width: Int(dims.width), height: Int(dims.height))
                self.status = .running
            }
        }
    }
}

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb)
        if Int(frameSize.width) != w || Int(frameSize.height) != h {
            DispatchQueue.main.async { self.frameSize = CGSize(width: w, height: h) }
        }
        onFrame?(pb)
    }
}

// MARK: - Preview

/// Full-bleed camera preview, aspect-filled, optionally mirrored.
struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    var mirrored: Bool

    func makeNSView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.previewLayer.session = session
        v.previewLayer.videoGravity = .resizeAspectFill
        apply(v)
        return v
    }

    func updateNSView(_ v: PreviewView, context: Context) { apply(v) }

    private func apply(_ v: PreviewView) {
        // Mirroring with a transform works for every camera, including ones
        // whose connection doesn't support isVideoMirrored.
        v.mirrored = mirrored
    }

    final class PreviewView: NSView {
        let previewLayer = AVCaptureVideoPreviewLayer()
        var mirrored = true { didSet { needsLayout = true } }

        override init(frame: NSRect) {
            super.init(frame: frame)
            layer = CALayer()
            wantsLayer = true
            layer?.backgroundColor = NSColor(red: 0.23, green: 0.16, blue: 0.13, alpha: 1).cgColor
            layer?.addSublayer(previewLayer)
        }
        required init?(coder: NSCoder) { fatalError() }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            previewLayer.frame = bounds
            if let c = previewLayer.connection, c.isVideoMirroringSupported {
                c.automaticallyAdjustsVideoMirroring = false
                c.isVideoMirrored = false
            }
            previewLayer.setAffineTransform(mirrored ? CGAffineTransform(scaleX: -1, y: 1) : .identity)
            CATransaction.commit()
        }
    }
}

/// Stand-in shown where the camera would be (no permission, no camera):
/// the same warm "room" gradient as the mockups.
struct CameraRoomBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x8C7462), Color(hex: 0x6B5546), Color(hex: 0x3E2E25)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color(red: 1, green: 0.925, blue: 0.784, opacity: 0.5), .clear],
                           center: UnitPoint(x: 0.18, y: 0.2), startRadius: 0, endRadius: 700)
            RadialGradient(colors: [Color(red: 0.08, green: 0.04, blue: 0.02, opacity: 0.6), .clear],
                           center: UnitPoint(x: 0.85, y: 0.85), startRadius: 0, endRadius: 600)
        }
    }
}
