import ARKit
import AVFoundation
import SwiftUI

@MainActor
final class Tracker: NSObject, ObservableObject, ARSessionDelegate {
    @Published private(set) var active = false
    @Published private(set) var cue = ""
    @Published var error: String?
    private var session: ARSession?
    private var counter = RepCounter()
    private var attempt = UUID()
    private var idleBefore = false
    private var lastTime = 0.0

    func start() async {
        guard !active else { return }
        let token = UUID()
        attempt = token
        guard ARFaceTrackingConfiguration.isSupported else {
            error = "Face tracking unavailable"
            return
        }
        let permission = await AVCaptureDevice.requestAccess(for: .video)
        guard token == attempt else { return }
        guard permission else { error = "Allow camera access"; return }
        guard UIApplication.shared.applicationState == .active else { return }
        let ar = ARSession()
        ar.delegateQueue = .main
        ar.delegate = self
        session = ar
        counter = RepCounter()
        lastTime = 0
        cue = "Phone under face"
        active = true
        idleBefore = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        ar.run(ARFaceTrackingConfiguration())
    }

    func stop() {
        attempt = UUID()
        guard active else { return }
        session?.delegate = nil
        session?.pause()
        session = nil
        active = false
        cue = ""
        UIApplication.shared.isIdleTimerDisabled = idleBefore
    }

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let face = frame.anchors.compactMap { $0 as? ARFaceAnchor }.first { $0.isTracked }
        let distance: Double?
        if let face, case .normal = frame.camera.trackingState {
            let p = (simd_inverse(frame.camera.transform) * face.transform).columns.3
            distance = abs(p.x) < 0.16 && abs(p.y) < 0.20 ? Double(-p.z) : nil
        } else { distance = nil }
        let t = frame.timestamp
        let id = ObjectIdentifier(session)
        MainActor.assumeIsolated {
            guard let current = self.session, ObjectIdentifier(current) == id, t - lastTime >= 0.025 else { return }
            lastTime = t
            if counter.feed(distance, at: t) { Book.shared.record() }
            let next: String
            if distance == nil { next = "Phone under face" }
            else {
                switch counter.phase {
                case .finding: next = "Hold high"
                case .ready: next = "Down"
                case .low: next = "Up"
                }
            }
            if cue != next { cue = next }
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        let id = ObjectIdentifier(session)
        Task { @MainActor in
            guard let current = self.session, ObjectIdentifier(current) == id else { return }
            self.stop()
            self.error = "Camera interrupted"
        }
    }

    nonisolated func sessionWasInterrupted(_ session: ARSession) {
        Task { @MainActor in
            if self.session === session { self.stop() }
        }
    }
}
