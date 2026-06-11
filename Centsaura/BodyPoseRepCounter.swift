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
// Camera + Vision landmark extraction. All counting decisions live in
// RepStateMachine (RepCountingEngine.swift), which is unit-tested with
// synthetic angle sequences — this class only reduces a pose observation to
// the one angle the exercise cares about, plus confidence and form checks.

final class BodyPoseRepCounter: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {

    let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "centsaura.pose", qos: .userInitiated)

    private let exercise: ChallengeType
    private let targetReps: Int
    /// (repCount, feedback message, depth 0...1)
    private let onUpdate: (Int, String, Double) -> Void
    private let onComplete: () -> Void

    private let machine: RepStateMachine
    // Reused across frames — allocating a new request per frame wastes work.
    private let poseRequest = VNDetectHumanBodyPoseRequest()

    // Only push UI updates when something visible changed; 30 publishes/sec
    // of identical state is wasted main-thread traffic.
    private var lastPublished: (count: Int, feedback: String, depthBucket: Int) = (-1, "", -1)
    private var completed = false

    init(
        exercise: ChallengeType,
        targetReps: Int,
        onUpdate: @escaping (Int, String, Double) -> Void,
        onComplete: @escaping () -> Void
    ) {
        self.exercise = exercise
        self.targetReps = targetReps
        self.onUpdate = onUpdate
        self.onComplete = onComplete
        switch exercise {
        case .squats: machine = RepStateMachine(config: .squat)
        case .situps: machine = RepStateMachine(config: .situp)
        default:      machine = RepStateMachine(config: .pushup)
        }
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
        guard !completed, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        try? handler.perform([poseRequest])

        guard let obs = poseRequest.results?.first else {
            publish(machine.repCount, positioningHint, 0)
            return
        }

        let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        process(obs, timestamp: timestamp)
    }

    // MARK: - Frame → RepFrame

    private func process(_ obs: VNHumanBodyPoseObservation, timestamp: TimeInterval) {
        guard let measured = measure(obs) else {
            publish(machine.repCount, positioningHint, 0)
            return
        }

        let update = machine.feed(RepFrame(
            angle: measured.angle,
            confidence: measured.confidence,
            formOK: measured.formOK,
            timestamp: timestamp
        ))

        publish(update.repCount, feedback(for: update), update.depth)

        if update.repCount >= targetReps && !completed {
            completed = true
            DispatchQueue.main.async { [weak self] in self?.onComplete() }
        }
    }

    private struct Measurement {
        let angle: Double
        let confidence: Double
        let formOK: Bool
    }

    /// Reduces the pose to (primary angle, confidence, form check). Averages
    /// both body sides when both are visible; uses whichever side is visible
    /// otherwise.
    private func measure(_ obs: VNHumanBodyPoseObservation) -> Measurement? {
        switch exercise {
        case .squats:
            // Knee angle: hip–knee–ankle
            let sides = [
                trackedAngle(obs, .leftHip, .leftKnee, .leftAnkle),
                trackedAngle(obs, .rightHip, .rightKnee, .rightAnkle)
            ].compactMap { $0 }
            guard !sides.isEmpty else { return nil }
            // Form: torso not folded onto the thighs (toe-touch cheat) —
            // shoulder–hip–knee angle stays open. Orientation-agnostic, so it
            // works however the phone is propped.
            let torso = [
                trackedAngle(obs, .leftShoulder, .leftHip, .leftKnee),
                trackedAngle(obs, .rightShoulder, .rightHip, .rightKnee)
            ].compactMap { $0 }
            let formOK = torso.isEmpty || torso.contains { $0.angle > 45 }
            return combine(sides, formOK: formOK)

        case .situps:
            // Hip angle: shoulder–hip–knee. High lying down, low sitting up.
            let sides = [
                trackedAngle(obs, .leftShoulder, .leftHip, .leftKnee),
                trackedAngle(obs, .rightShoulder, .rightHip, .rightKnee)
            ].compactMap { $0 }
            guard !sides.isEmpty else { return nil }
            return combine(sides, formOK: true)

        default:
            // Push-ups: elbow angle shoulder–elbow–wrist
            let sides = [
                trackedAngle(obs, .leftShoulder, .leftElbow, .leftWrist),
                trackedAngle(obs, .rightShoulder, .rightElbow, .rightWrist)
            ].compactMap { $0 }
            guard !sides.isEmpty else { return nil }
            // Form: body line straight (shoulder–hip–ankle near 180°) so
            // knee-down "arm pumps" with a sagging body don't count.
            // Angle-based, so it holds for any camera orientation.
            let bodyLine = [
                trackedAngle(obs, .leftShoulder, .leftHip, .leftAnkle),
                trackedAngle(obs, .rightShoulder, .rightHip, .rightAnkle)
            ].compactMap { $0 }
            let formOK = bodyLine.isEmpty || bodyLine.contains { $0.angle > 140 }
            return combine(sides, formOK: formOK)
        }
    }

    private func combine(_ sides: [(angle: Double, confidence: Double)], formOK: Bool) -> Measurement {
        let angle = sides.map(\.angle).reduce(0, +) / Double(sides.count)
        let confidence = sides.map(\.confidence).min() ?? 0
        return Measurement(angle: angle, confidence: confidence, formOK: formOK)
    }

    /// Angle at the middle joint plus the weakest landmark confidence of the
    /// three. Returns nil when any joint is missing entirely — the state
    /// machine's confidence gate handles the borderline cases.
    private func trackedAngle(
        _ obs: VNHumanBodyPoseObservation,
        _ a: VNHumanBodyPoseObservation.JointName,
        _ vertex: VNHumanBodyPoseObservation.JointName,
        _ c: VNHumanBodyPoseObservation.JointName
    ) -> (angle: Double, confidence: Double)? {
        guard
            let pa = try? obs.recognizedPoint(a),
            let pv = try? obs.recognizedPoint(vertex),
            let pc = try? obs.recognizedPoint(c),
            pa.confidence > 0, pv.confidence > 0, pc.confidence > 0
        else { return nil }
        let angle = PoseGeometry.jointAngle(pa.location, vertex: pv.location, pc.location)
        let confidence = Double(min(pa.confidence, pv.confidence, pc.confidence))
        return (angle, confidence)
    }

    // MARK: - Feedback copy

    private var positioningHint: String {
        switch exercise {
        case .squats: return "Step back so the camera sees your hips and knees"
        case .situps: return "Prop phone sideways so the camera sees your torso"
        default:      return "Prop phone sideways so the camera sees your arms"
        }
    }

    private func feedback(for update: RepUpdate) -> String {
        switch update.event {
        case .repCounted:
            return update.repCount >= targetReps ? "Done!" : "Rep \(update.repCount)!"
        case .repRejectedTooFast:
            return "Too fast — control the movement"
        case .repRejectedBadForm:
            switch exercise {
            case .squats: return "Keep your chest up — rep not counted"
            case .situps: return "Full sit-ups only — rep not counted"
            default:      return "Keep your body straight — rep not counted"
            }
        case .lowConfidence:
            return positioningHint
        case .none:
            switch update.phase {
            case .up:         return downCue
            case .descending: return update.depth > 0.6 ? "Almost there — go lower" : downCue
            case .down:       return upCue
            case .ascending:  return upCue
            }
        }
    }

    private var downCue: String {
        switch exercise {
        case .squats: return "Squat down ↓"
        case .situps: return "Sit up ↑"
        default:      return "Lower down ↓"
        }
    }

    private var upCue: String {
        switch exercise {
        case .squats: return "Stand tall ↑"
        case .situps: return "Lie back ↓"
        default:      return "Push up ↑"
        }
    }

    // MARK: - Publish (deduplicated)

    private func publish(_ count: Int, _ feedback: String, _ depth: Double) {
        let bucket = Int(depth * 50)   // quantize so tiny jitter doesn't spam the UI
        guard count != lastPublished.count
            || feedback != lastPublished.feedback
            || bucket != lastPublished.depthBucket
        else { return }
        lastPublished = (count, feedback, bucket)
        DispatchQueue.main.async { [weak self] in
            self?.onUpdate(count, feedback, depth)
        }
    }
}
