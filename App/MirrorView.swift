import AVFoundation
import SwiftUI

/// The camera as a mirror. It is on only while this page shows, and nothing is recorded.
struct MirrorView: View {
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)

    var body: some View {
        Group {
            switch access {
            case .authorized:
                if AVCaptureDevice.default(for: .video) == nil { message("ไม่พบกล้อง") } else {
                    CameraPreview()
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: Theme.cardRadius, style: .continuous))
                        .accessibilityLabel("ภาพจากกล้อง")
                }
            case .notDetermined: message("กำลังขออนุญาตใช้กล้อง…")
            default:
                VStack(spacing: 12) {
                    message("ยังไม่ได้อนุญาตให้ใช้กล้อง").frame(maxHeight: 24)
                    Button {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
                    } label: {
                        Text("เปิดการตั้งค่าระบบ…").font(.detail).padding(.horizontal, 12).frame(height: 28).card(cornerRadius: 14)
                    }
                    .buttonStyle(.island)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            guard access == .notDetermined else { return }
            _ = await AVCaptureDevice.requestAccess(for: .video)
            access = AVCaptureDevice.authorizationStatus(for: .video)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text).font(.detail).foregroundStyle(.description).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct CameraPreview: NSViewRepresentable {
    func makeNSView(context: Context) -> CameraView { CameraView() }
    func updateNSView(_ view: CameraView, context: Context) {}
    static func dismantleNSView(_ view: CameraView, coordinator: ()) { view.camera.stop() }
}

private final class CameraView: NSView {
    let camera = Camera()

    init() {
        super.init(frame: .zero)
        let preview = AVCaptureVideoPreviewLayer(session: camera.session)
        preview.videoGravity = .resizeAspectFill
        preview.backgroundColor = .black
        layer = preview
        wantsLayer = true
        camera.start { [weak preview] in
            guard let connection = preview?.connection, connection.isVideoMirroringSupported else { return }
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
    }

    required init?(coder: NSCoder) { nil }
}

/// Starting and stopping the camera takes a moment, so it happens away from the main thread, always in order.
private nonisolated final class Camera: @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "camera")

    func start(onReady: @escaping @MainActor () -> Void) {
        queue.async { [self] in
            guard let device = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { return }
            session.beginConfiguration()
            session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .high // The mirror is no larger.
            session.addInput(input)
            session.commitConfiguration()
            DispatchQueue.main.async { MainActor.assumeIsolated(onReady) }
            session.startRunning()
        }
    }

    func stop() {
        queue.async { [self] in
            session.stopRunning()
            session.inputs.forEach(session.removeInput)
        }
    }
}
