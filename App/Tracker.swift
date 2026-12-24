import SwiftUI
import AVFoundation
import Vision
import CoreImage
import ImageIO

typealias Joint = VNHumanBodyPoseObservation.JointName
struct PoseFrame {
    let image: CGImage
    let points: [Joint:CGPoint]
    let cue: String
    let angle: Int?
    let counted: Bool
    var face: CGRect? = nil
    var travel: Double = 0
}

final class PoseCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label:"pushcall.pose",qos:.userInitiated)
    private let session = AVCaptureSession()
    private let context = CIContext()
    private let request = VNDetectHumanBodyPoseRequest()
    var selfie = true
    private var proximity = SelfieCounter()
    private let faces = VNDetectFaceRectanglesRequest()
    private var rotation = 0
    private var missed = 0
    private var previousArm: Joint?
    private var counter = RepCounter()
    private var last = -Double.infinity
    private var failures = 0
    private var observers = [NSObjectProtocol]()
    var deliver: ((PoseFrame?) -> Void)?

    func run() {
        queue.async { [self] in
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:.front),
                  let input = try? AVCaptureDeviceInput(device:device),session.canAddInput(input) else { deliver?(nil); return }
            if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
            session.addInput(input)
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self,queue:queue)
            guard session.canAddOutput(output) else { deliver?(nil); return }
            session.addOutput(output)
            guard let connection = output.connection(with:.video) else { deliver?(nil); return }
            connection.videoOrientation = .portrait
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            for name in [AVCaptureSession.runtimeErrorNotification,AVCaptureSession.wasInterruptedNotification] {
                observers.append(NotificationCenter.default.addObserver(forName:name,object:session,queue:nil) { [weak self] _ in
                    self?.deliver?(nil)
                })
            }
            session.startRunning()
            if !session.isRunning { deliver?(nil) }
        }
    }

    func stop() {
        queue.async { [self] in
            for token in observers { NotificationCenter.default.removeObserver(token) }
            observers.removeAll()
            session.stopRunning()
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let t = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        guard t-last >= 0.048, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        last = t
        let ci = CIImage(cvPixelBuffer:buffer)
        guard let image = context.createCGImage(ci,from:ci.extent) else { deliver?(nil); return }
        if selfie {
            var box: CGRect?
            do {
                try VNImageRequestHandler(cvPixelBuffer:buffer,orientation:.up,options:[:]).perform([faces])
                box = faces.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width })?.boundingBox
                failures = 0
            } catch {
                failures += 1
                if failures >= 12 { deliver?(nil); return }
            }
            let width = box.map { Double($0.width) }
            let counted = proximity.feed(width,at:t)
            let cue: String
            if box == nil { cue = proximity.phase == .low ? "Push back up" : "Look at the camera" }
            else if (width ?? 0) < 0.09 { cue = "Move closer" }
            else {
                switch proximity.phase {
                case .finding: cue = "Hold at the top"
                case .high: cue = "Lower down"
                case .low: cue = "Push back up"
                }
            }
            deliver?(PoseFrame(image:image,points:[:],cue:cue,angle:nil,counted:counted,
                               face:box,travel:proximity.progress))
            return
        }
        var points = [Joint:CGPoint]()
        var quality = [Joint:Float]()
        do {
            let orientations: [CGImagePropertyOrientation] = [.up,.left,.right]
            let orientation = orientations[rotation]
            try VNImageRequestHandler(cvPixelBuffer:buffer,orientation:orientation,options:[:]).perform([request])
            if let pose = request.results?.first {
                for (key,p) in try pose.recognizedPoints(.all) where p.confidence >= 0.18 {
                    let x = p.location.x, y = 1-p.location.y
                    let mapped: CGPoint
                    switch rotation {
                    case 1: mapped = CGPoint(x:1-y,y:x)
                    case 2: mapped = CGPoint(x:y,y:1-x)
                    default: mapped = CGPoint(x:x,y:y)
                    }
                    points[key] = CGPoint(x:mapped.x*ci.extent.width,y:mapped.y*ci.extent.height)
                    quality[key] = p.confidence
                }
            }
            failures = 0
        } catch {
            failures += 1
            if failures >= 12 { deliver?(nil); return }
        }
        let sides: [[Joint]] = [[.leftShoulder,.leftElbow,.leftWrist,.leftHip,.rightHip],
                                 [.rightShoulder,.rightElbow,.rightWrist,.rightHip,.leftHip]]
        var angle: Double?
        var best: Float = -1
        var complete = false
        var chosen: Joint?
        for j in sides {
            guard let s = points[j[0]],let e = points[j[1]],let w = points[j[2]],let h = points[j[3]] ?? points[j[4]] else { continue }
            complete = true
            let score = j.prefix(3).compactMap { quality[$0] }.reduce(Float(0),+) + (previousArm == j[0] ? Float(0.45) : 0)
            if let a = Arm(shoulder:s,elbow:e,wrist:w,hip:h).angle, score > best {
                angle = a
                best = score
                chosen = j[0]
            }
        }
        if let chosen { previousArm = chosen; missed = 0 }
        else {
            missed += 1
            if missed >= 4 { rotation = (rotation+1)%3; missed = 0 }
        }
        let counted = counter.feed(angle,at:t)
        let cue: String
        if angle != nil {
            switch counter.phase {
            case .finding: cue = "Straighten arms and hold"
            case .ready: cue = "Lower your chest"
            case .low: cue = "Push back up"
            }
        } else if points.isEmpty { cue = "Step into view" }
        else if complete { cue = "Turn sideways in a plank" }
        else if points[.leftHip] == nil && points[.rightHip] == nil { cue = "Move back to show your hips" }
        else { cue = "Show shoulder, elbow and wrist" }
        deliver?(PoseFrame(image:image,points:points,cue:cue,angle:angle.map { Int($0.rounded()) },counted:counted))
    }
}

@MainActor
final class Tracker: ObservableObject {
    @Published private(set) var active = false
    @Published private(set) var frame: PoseFrame?
    @Published var error: String?
    private var camera: PoseCamera?
    private var attempt = UUID()
    private var idleBefore = false

    func start(selfie: Bool) async {
        guard !active else { return }
        let token = UUID()
        attempt = token
        let allowed = await AVCaptureDevice.requestAccess(for:.video)
        guard token == attempt else { return }
        guard allowed else { error = "Allow camera access in Settings"; return }
        let source = PoseCamera()
        source.selfie = selfie
        source.deliver = { [weak self] result in
            Task { @MainActor in
                guard let self, self.attempt == token else { return }
                guard let result else { self.stop(); self.error = "Camera interrupted. Tap Start to retry."; return }
                self.frame = result
                if result.counted { Book.shared.record() }
            }
        }
        camera = source
        active = true
        idleBefore = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        source.run()
        Task {
            try? await Task.sleep(for:.seconds(8))
            if attempt == token && frame == nil { stop(); error = "No camera image. Tap Start to retry." }
        }
    }

    func stop() {
        attempt = UUID()
        guard active else { return }
        camera?.stop()
        camera = nil
        active = false
        frame = nil
        UIApplication.shared.isIdleTimerDisabled = idleBefore
    }
}
