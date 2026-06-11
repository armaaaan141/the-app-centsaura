import Foundation
import CoreGraphics

// Test harness for RepCountingEngine — run with:
//   swift /tmp/centsaura-rep-tests/engine.swift /tmp/centsaura-rep-tests/main.swift

var passed = 0
var failed = 0

func expect(_ condition: Bool, _ name: String) {
    if condition { passed += 1; print("  ✓ \(name)") }
    else { failed += 1; print("  ✗ FAILED: \(name)") }
}

func expectEqual<T: Equatable>(_ a: T, _ b: T, _ name: String) {
    if a == b { passed += 1; print("  ✓ \(name)") }
    else { failed += 1; print("  ✗ FAILED: \(name) — got \(a), expected \(b)") }
}

// ── PoseGeometry.jointAngle ─────────────────────────────────────────────────
print("PoseGeometry.jointAngle:")

// Right angle: a above vertex, c to the right of vertex
expectEqual(
    round(PoseGeometry.jointAngle(CGPoint(x: 0, y: 1), vertex: .zero, CGPoint(x: 1, y: 0))),
    90, "perpendicular segments = 90°"
)
// Straight line: a left, c right
expectEqual(
    round(PoseGeometry.jointAngle(CGPoint(x: -1, y: 0), vertex: .zero, CGPoint(x: 1, y: 0))),
    180, "collinear opposite segments = 180°"
)
// Fully folded: both on same side
expectEqual(
    round(PoseGeometry.jointAngle(CGPoint(x: 1, y: 0), vertex: .zero, CGPoint(x: 2, y: 0))),
    0, "folded segments = 0°"
)
// 45°
expectEqual(
    round(PoseGeometry.jointAngle(CGPoint(x: 1, y: 1), vertex: .zero, CGPoint(x: 1, y: 0))),
    45, "diagonal = 45°"
)
// Scale invariance
let small = PoseGeometry.jointAngle(CGPoint(x: 0.01, y: 0.013), vertex: .zero, CGPoint(x: 0.02, y: 0))
let large = PoseGeometry.jointAngle(CGPoint(x: 100, y: 130), vertex: .zero, CGPoint(x: 200, y: 0))
expect(abs(small - large) < 0.0001, "scale invariant")
// Position invariance
let origin = PoseGeometry.jointAngle(CGPoint(x: 0, y: 1), vertex: .zero, CGPoint(x: 1, y: 0))
let shifted = PoseGeometry.jointAngle(CGPoint(x: 5, y: 8), vertex: CGPoint(x: 5, y: 7), CGPoint(x: 6, y: 7))
expect(abs(origin - shifted) < 0.0001, "position invariant")
// Degenerate input (vertex == endpoint) doesn't crash
_ = PoseGeometry.jointAngle(.zero, vertex: .zero, CGPoint(x: 1, y: 0))
expect(true, "degenerate input doesn't crash")

// ── Helpers to drive the machine ────────────────────────────────────────────

/// Feeds a sequence of (angle, dt) frames, returns final machine + events seen.
@discardableResult
func run(
    _ machine: RepStateMachine,
    angles: [Double],
    dt: TimeInterval = 0.1,
    startTime: TimeInterval = 0,
    confidence: Double = 0.9,
    formOK: Bool = true
) -> [RepUpdate.Event] {
    var events: [RepUpdate.Event] = []
    for (i, angle) in angles.enumerated() {
        let update = machine.feed(RepFrame(
            angle: angle, confidence: confidence, formOK: formOK,
            timestamp: startTime + Double(i + 1) * dt
        ))
        events.append(update.event)
    }
    return events
}

/// One clean pushup-shaped cycle: 170 → 80 → 170, 12 frames ≈ 1.2s at dt 0.1
let cleanCycle: [Double] = [170, 150, 130, 110, 95, 85, 80, 85, 100, 130, 150, 170]

// ── State machine: counting ─────────────────────────────────────────────────
print("RepStateMachine — counting:")

var m = RepStateMachine(config: .pushup)
var events = run(m, angles: cleanCycle)
expectEqual(m.repCount, 1, "one full cycle counts one rep")
expect(events.contains(.repCounted), "repCounted event fired")

m = RepStateMachine(config: .pushup)
run(m, angles: cleanCycle + cleanCycle + cleanCycle)
expectEqual(m.repCount, 3, "three cycles count three reps")

// ── Hysteresis: jitter around a threshold must not double-count ─────────────
print("RepStateMachine — hysteresis:")

m = RepStateMachine(config: .pushup)
// Bounce around the down threshold (90): crossing in/out of 90 repeatedly
// mid-rep must not create extra reps.
run(m, angles: [170, 120, 92, 88, 92, 88, 92, 88, 85, 120, 170])
expectEqual(m.repCount, 1, "jitter at down threshold still one rep")

m = RepStateMachine(config: .pushup)
// Jitter near the top (160) without ever reaching the bottom: no reps.
run(m, angles: [170, 158, 162, 158, 162, 158, 162, 170])
expectEqual(m.repCount, 0, "jitter at up threshold counts nothing")

// ── Range of motion: partial reps rejected ──────────────────────────────────
print("RepStateMachine — range of motion:")

m = RepStateMachine(config: .pushup)
// Descends only to 100 (never below 90) then back up — partial rep.
run(m, angles: [170, 140, 110, 100, 110, 140, 170])
expectEqual(m.repCount, 0, "partial rep (no bottom) rejected")

m = RepStateMachine(config: .pushup)
// Reaches bottom but only rises to 140 (never above 160), then bottom again,
// then full top: that's ONE rep (one full top-to-top crossing), not two.
run(m, angles: [170, 120, 80, 120, 140, 120, 80, 120, 170])
expectEqual(m.repCount, 1, "incomplete lockout merges into one rep")

// ── Min-time gate: too-fast reps rejected ───────────────────────────────────
print("RepStateMachine — speed gate:")

m = RepStateMachine(config: .pushup)
// Full cycle in 3 frames at dt 0.05 = 0.15s < 0.5s minimum
events = run(m, angles: [170, 80, 170], dt: 0.05)
expectEqual(m.repCount, 0, "0.15s cycle rejected as too fast")
expect(events.contains(.repRejectedTooFast), "tooFast event fired")

m = RepStateMachine(config: .pushup)
// Same shape but slow enough
run(m, angles: [170, 80, 170], dt: 0.4)
expectEqual(m.repCount, 1, "slow 3-frame cycle counts")

// ── Confidence gate: low confidence holds state ─────────────────────────────
print("RepStateMachine — confidence gate:")

m = RepStateMachine(config: .pushup)
run(m, angles: [170, 120, 80])              // get into .down
expectEqual(m.phase, RepPhase.down, "machine is down before dropout")
// Garbage angles at low confidence must not move the machine
events = run(m, angles: [170, 170, 170], startTime: 0.3, confidence: 0.1)
expectEqual(m.phase, RepPhase.down, "low-confidence frames hold state")
expect(events.allSatisfy { $0 == .lowConfidence }, "lowConfidence events emitted")
expectEqual(m.repCount, 0, "no rep counted from low-confidence frames")
// Confidence returns, finish the rep properly
run(m, angles: [100, 130, 170], startTime: 0.6)
expectEqual(m.repCount, 1, "rep completes after confidence returns")

// ── Form validation: bad form rejects the rep ───────────────────────────────
print("RepStateMachine — form validation:")

m = RepStateMachine(config: .pushup)
events = run(m, angles: cleanCycle, formOK: false)
expectEqual(m.repCount, 0, "cycle with bad form throughout rejected")
expect(events.contains(.repRejectedBadForm), "badForm event fired")

m = RepStateMachine(config: .pushup)
// Mostly good form with one bad frame — should still count (ratio gate)
var evs: [RepUpdate.Event] = []
for (i, angle) in cleanCycle.enumerated() {
    let u = m.feed(RepFrame(angle: angle, confidence: 0.9, formOK: i != 5,
                            timestamp: Double(i + 1) * 0.1))
    evs.append(u.event)
}
expectEqual(m.repCount, 1, "one bad-form frame out of 12 still counts")

// ── Depth output ────────────────────────────────────────────────────────────
print("RepStateMachine — depth feedback:")

m = RepStateMachine(config: .pushup)
var u = m.feed(RepFrame(angle: 170, confidence: 0.9, formOK: true, timestamp: 0.1))
expectEqual(u.depth, 0, "fully up = depth 0")
u = m.feed(RepFrame(angle: 80, confidence: 0.9, formOK: true, timestamp: 0.2))
expectEqual(u.depth, 1, "below down threshold = depth 1")
u = m.feed(RepFrame(angle: 125, confidence: 0.9, formOK: true, timestamp: 0.3))
expect(abs(u.depth - 0.5) < 0.01, "midpoint angle = depth 0.5")

// ── Squat + situp configs sanity ────────────────────────────────────────────
print("RepStateMachine — other exercises:")

m = RepStateMachine(config: .squat)
run(m, angles: cleanCycle)  // same thresholds as pushup
expectEqual(m.repCount, 1, "squat config counts a clean knee-angle cycle")

m = RepStateMachine(config: .situp)
// Hip angle: lying ≈ 130 (high), sitting up ≈ 60 (low)
run(m, angles: [130, 115, 95, 75, 65, 60, 70, 90, 105, 120, 130])
expectEqual(m.repCount, 1, "situp config counts a clean hip-angle cycle")

// ── Reset ───────────────────────────────────────────────────────────────────
m = RepStateMachine(config: .pushup)
run(m, angles: cleanCycle)
m.reset()
expectEqual(m.repCount, 0, "reset clears count")
expectEqual(m.phase, RepPhase.up, "reset returns to up")

print("\n\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
