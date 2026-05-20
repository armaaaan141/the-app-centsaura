import AVFoundation
import Vision
import SwiftUI
import UIKit

// MARK: - Camera Preview

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

// MARK: - Body Pose Rep Counter

final class BodyPoseRepCounter: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {

    let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "centsaura.pose", qos: .userInitiated)

    private let exercise: ChallengeType
    private let targetReps: Int
    private let onUpdate: (Int, String) -> Void
    private let onComplete: () -> Void

    private var repCount = 0
    private var isDown = false
    private var cooldown = 0
    private let cooldownFrames = 20

    init(
        exercise: ChallengeType,
        targetReps: Int,
        onUpdate: @escaping (Int, String) -> Void,
        onComplete: @escaping () -> Void
    ) {
        self.exercise = exercise
        self.targetReps = targetReps
        self.onUpdate = onUpdate
        self.onComplete = onComplete
        super.init()
        configureSession()
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .medium

        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else { session.commitConfiguration(); return }

        session.addInput(input)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
        session.commitConfiguration()
    }

    func start() {
        queue.async { [weak self] in
            self?.session.startRunning()
        }
    }

    func stop() {
        queue.async { [weak self] in
            self?.session.stopRunning()
        }
    }

    // MARK: - Sample Buffer

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        try? handler.perform([request])

        guard let obs = request.results?.first as? VNHumanBodyPoseObservation else {
            publish(repCount, "Position yourself in frame")
            return
        }
        process(obs)
    }

    // MARK: - Exercise Dispatch

    private func process(_ obs: VNHumanBodyPoseObservation) {
        switch exercise {
        case .pushups: processPushUp(obs)
        case .situps:  processSitUp(obs)
        case .squats:  processSquat(obs)
        default:       processPushUp(obs)
        }
    }

    // MARK: - Push-up

    private func processPushUp(_ obs: VNHumanBodyPoseObservation) {
        let leftAngle = elbowAngle(obs, side: .left)
        let rightAngle = elbowAngle(obs, side: .right)
        guard let angle = leftAngle ?? rightAngle else {
            publish(repCount, "Prop phone sideways so camera sees your arms")
            return
        }
        let feedback = angle < 105 ? "Down ↓ — push up!" : angle > 155 ? "Arms extended ↑" : "Keep going..."
        tick(angle: angle, downThreshold: 105, upThreshold: 155, feedback: feedback)
    }

    private enum Side { case left, right }

    private func elbowAngle(_ obs: VNHumanBodyPoseObservation, side: Side) -> Double? {
        let (s, e, w): (VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)
        switch side {
        case .left:  (s, e, w) = (.leftShoulder, .leftElbow, .leftWrist)
        case .right: (s, e, w) = (.rightShoulder, .rightElbow, .rightWrist)
        }
        guard let p1 = joint(obs, s), let p2 = joint(obs, e), let p3 = joint(obs, w) else { return nil }
        return angleDeg(p1, p2, p3)
    }

    // MARK: - Sit-up

    private func processSitUp(_ obs: VNHumanBodyPoseObservation) {
        guard
            let ls = joint(obs, .leftShoulder), let rs = joint(obs, .rightShoulder),
            let lh = joint(obs, .leftHip),      let rh = joint(obs, .rightHip)
        else {
            publish(repCount, "Prop phone sideways so camera sees your torso")
            return
        }
        let shoulderY = (ls.y + rs.y) / 2
        let hipY = (lh.y + rh.y) / 2
        // In Vision coords y increases upward; sitting up means shoulders rise above hips
        let rise = (shoulderY - hipY) * 100   // scale: ~0 flat, ~20+ sitting
        let feedback = rise < 3 ? "Lie back down ↓" : rise > 18 ? "Sit up ↑ — lower!" : "Keep going..."
        tick(angle: rise, downThreshold: 3, upThreshold: 18, feedback: feedback)
    }

    // MARK: - Squat

    private func processSquat(_ obs: VNHumanBodyPoseObservation) {
        let leftAngle  = kneeAngle(obs, side: .left)
        let rightAngle = kneeAngle(obs, side: .right)
        guard let angle = leftAngle ?? rightAngle else {
            publish(repCount, "Prop phone sideways so camera sees your legs")
            return
        }
        let feedback = angle < 110 ? "Squat low ↓" : angle > 155 ? "Stand tall ↑" : "Keep going..."
        tick(angle: angle, downThreshold: 110, upThreshold: 155, feedback: feedback)
    }

    private func kneeAngle(_ obs: VNHumanBodyPoseObservation, side: Side) -> Double? {
        let (h, k, a): (VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)
        switch side {
        case .left:  (h, k, a) = (.leftHip, .leftKnee, .leftAnkle)
        case .right: (h, k, a) = (.rightHip, .rightKnee, .rightAnkle)
        }
        guard let p1 = joint(obs, h), let p2 = joint(obs, k), let p3 = joint(obs, a) else { return nil }
        return angleDeg(p1, p2, p3)
    }

    // MARK: - Rep State Machine

    private func tick(angle: Double, downThreshold: Double, upThreshold: Double, feedback: String) {
        if cooldown > 0 { cooldown -= 1; return }

        if !isDown && angle < downThreshold {
            isDown = true
            publish(repCount, feedback)
        } else if isDown && angle > upThreshold {
            isDown = false
            cooldown = cooldownFrames
            repCount += 1
            publish(repCount, feedback)
            if repCount >= targetReps {
                DispatchQueue.main.async { [weak self] in self?.onComplete() }
            }
        } else {
            publish(repCount, feedback)
        }
    }

    // MARK: - Helpers

    private func joint(_ obs: VNHumanBodyPoseObservation, _ name: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
        guard let p = try? obs.recognizedPoint(name), p.confidence > 0.3 else { return nil }
        return p.location
    }

    private func angleDeg(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
        let v1 = CGVector(dx: a.x - b.x, dy: a.y - b.y)
        let v2 = CGVector(dx: c.x - b.x, dy: c.y - b.y)
        let dot = v1.dx * v2.dx + v1.dy * v2.dy
        let mag = sqrt((v1.dx * v1.dx + v1.dy * v1.dy) * (v2.dx * v2.dx + v2.dy * v2.dy))
        guard mag > 0 else { return 0 }
        return acos(max(-1, min(1, dot / mag))) * 180 / .pi
    }

    private func publish(_ count: Int, _ feedback: String) {
        DispatchQueue.main.async { [weak self] in
            self?.onUpdate(count, feedback)
        }
    }
}
