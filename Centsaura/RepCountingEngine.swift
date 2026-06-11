import Foundation
import CoreGraphics

// MARK: - Pose Geometry
// Pure math helpers — no camera, no Vision. Unit-testable with synthetic points.

enum PoseGeometry {

    /// Angle in degrees at `vertex` between segments vertex→a and vertex→c.
    /// Scale- and position-invariant (built on the dot product of the two
    /// limb vectors), which is why the rep engine works on angles instead of
    /// raw landmark coordinates.
    static func jointAngle(_ a: CGPoint, vertex: CGPoint, _ c: CGPoint) -> Double {
        let v1 = CGVector(dx: a.x - vertex.x, dy: a.y - vertex.y)
        let v2 = CGVector(dx: c.x - vertex.x, dy: c.y - vertex.y)
        let dot = v1.dx * v2.dx + v1.dy * v2.dy
        let magProduct = sqrt((v1.dx * v1.dx + v1.dy * v1.dy) * (v2.dx * v2.dx + v2.dy * v2.dy))
        guard magProduct > 0 else { return 0 }
        let cosine = max(-1.0, min(1.0, Double(dot / magProduct)))
        return acos(cosine) * 180.0 / .pi
    }
}

// MARK: - Rep Engine Config

struct RepEngineConfig: Equatable {
    /// Angle must drop BELOW this to register the bottom of a rep.
    let downEnterAngle: Double
    /// Angle must rise ABOVE this to register the top of a rep.
    /// The gap between the two thresholds is the hysteresis band that stops
    /// jitter near a single boundary from double-counting.
    let upExitAngle: Double
    /// Full cycles faster than this are rejected as fake/rapid motion.
    let minRepDuration: TimeInterval
    /// Below this landmark confidence the machine holds state instead of
    /// acting on garbage angles.
    let minConfidence: Double
    /// Fraction of frames in a cycle allowed to fail form validation before
    /// the rep is rejected.
    let maxBadFormRatio: Double

    static let pushup = RepEngineConfig(
        downEnterAngle: 90,   // elbow angle (shoulder–elbow–wrist)
        upExitAngle: 160,
        minRepDuration: 0.5,
        minConfidence: 0.3,
        maxBadFormRatio: 0.4
    )

    static let squat = RepEngineConfig(
        downEnterAngle: 90,   // knee angle (hip–knee–ankle)
        upExitAngle: 160,
        minRepDuration: 0.5,
        minConfidence: 0.3,
        maxBadFormRatio: 0.4
    )

    static let situp = RepEngineConfig(
        downEnterAngle: 70,   // hip angle (shoulder–hip–knee): low = sitting up
        upExitAngle: 110,     // high = lying back down
        minRepDuration: 0.5,
        minConfidence: 0.3,
        maxBadFormRatio: 0.5
    )
}

// MARK: - Rep Frame / Update

/// One processed camera frame's worth of pose data, already reduced to the
/// single angle the exercise cares about.
struct RepFrame {
    let angle: Double
    /// Minimum confidence across the joints that produced `angle`.
    let confidence: Double
    /// Whether body-form validation passed for this frame (e.g. body line
    /// straight for push-ups). Used to reject fake reps.
    let formOK: Bool
    let timestamp: TimeInterval
}

enum RepPhase: String {
    case up, descending, down, ascending
}

struct RepUpdate: Equatable {
    enum Event: Equatable {
        case none
        case repCounted
        case repRejectedTooFast
        case repRejectedBadForm
        case lowConfidence
    }

    let phase: RepPhase
    let repCount: Int
    /// 0 = at/above the up threshold, 1 = at/below the down threshold.
    /// Drives the real-time depth bar so users can self-correct.
    let depth: Double
    let event: Event
}

// MARK: - Rep State Machine
// Hysteresis state machine: UP → DESCENDING → DOWN → ASCENDING → UP.
// A rep is counted only on a complete cycle that crossed BOTH thresholds,
// took at least `minRepDuration`, and kept acceptable form. Low-confidence
// frames hold the current state rather than feeding noise into transitions.

final class RepStateMachine {

    private let config: RepEngineConfig
    private(set) var phase: RepPhase = .up
    private(set) var repCount = 0

    // Per-cycle bookkeeping (a cycle starts when we leave .up)
    private var cycleStart: TimeInterval?
    private var cycleFrames = 0
    private var cycleBadFormFrames = 0
    // Timestamp of the previous frame — the descent began somewhere between
    // the last fully-up frame and the first below-threshold frame, so the
    // cycle clock starts at the former for an honest duration estimate.
    private var previousTimestamp: TimeInterval?

    init(config: RepEngineConfig) {
        self.config = config
    }

    func reset() {
        phase = .up
        repCount = 0
        cycleStart = nil
        cycleFrames = 0
        cycleBadFormFrames = 0
        previousTimestamp = nil
    }

    @discardableResult
    func feed(_ frame: RepFrame) -> RepUpdate {
        defer { previousTimestamp = frame.timestamp }

        // Confidence gate: hold state, don't act on unreliable angles.
        guard frame.confidence >= config.minConfidence else {
            return update(event: .lowConfidence, angle: nil)
        }

        if cycleStart != nil {
            cycleFrames += 1
            if !frame.formOK { cycleBadFormFrames += 1 }
        }

        var event: RepUpdate.Event = .none

        // Cascade transitions until the state is stable for this frame.
        // A dropped camera frame can jump the angle across several states
        // (e.g. 170° → 80°); processing one transition per frame would wedge
        // the machine. Transition guards are mutually exclusive between
        // consecutive states, so this always terminates.
        var transitioned = true
        while transitioned {
            transitioned = false

            switch phase {
            case .up:
                if frame.angle < config.upExitAngle {
                    phase = .descending
                    cycleStart = previousTimestamp ?? frame.timestamp
                    cycleFrames = 1
                    cycleBadFormFrames = frame.formOK ? 0 : 1
                    transitioned = true
                }

            case .descending:
                if frame.angle < config.downEnterAngle {
                    phase = .down
                    transitioned = true
                } else if frame.angle > config.upExitAngle {
                    // Came back up without reaching the bottom — partial rep.
                    // Range-of-motion validation: no count, quietly reset.
                    phase = .up
                    resetCycle()
                }

            case .down:
                if frame.angle > config.downEnterAngle {
                    phase = .ascending
                    transitioned = true
                }

            case .ascending:
                if frame.angle > config.upExitAngle {
                    event = finishCycle(at: frame.timestamp)
                    phase = .up
                    resetCycle()
                } else if frame.angle < config.downEnterAngle {
                    // Dipped back to the bottom mid-ascent — still the same cycle.
                    phase = .down
                }
            }
        }

        return update(event: event, angle: frame.angle)
    }

    private func finishCycle(at timestamp: TimeInterval) -> RepUpdate.Event {
        let duration = timestamp - (cycleStart ?? timestamp)
        guard duration >= config.minRepDuration else {
            return .repRejectedTooFast
        }
        if cycleFrames > 0,
           Double(cycleBadFormFrames) / Double(cycleFrames) > config.maxBadFormRatio {
            return .repRejectedBadForm
        }
        repCount += 1
        return .repCounted
    }

    private func resetCycle() {
        cycleStart = nil
        cycleFrames = 0
        cycleBadFormFrames = 0
    }

    private func update(event: RepUpdate.Event, angle: Double?) -> RepUpdate {
        let depth: Double
        if let angle {
            let range = config.upExitAngle - config.downEnterAngle
            depth = range > 0
                ? max(0, min(1, (config.upExitAngle - angle) / range))
                : 0
        } else {
            depth = 0
        }
        return RepUpdate(phase: phase, repCount: repCount, depth: depth, event: event)
    }
}
