// Pure logic for the four-finger swipe: no system calls, so it can be tested (see tests/).

import CoreGraphics

enum SwipeDirection { case left, right }

/// Turns raw trackpad touches into at most one horizontal swipe per four-finger contact.
struct FourFingerSwipe {
    /// Distance the fingers must travel, as a fraction of the trackpad's width.
    static let threshold: CGFloat = 0.07

    private var start: [AnyHashable: CGPoint] = [:]
    private(set) var isTracking = false
    /// Set once a swipe fired or was rejected; cleared when the fingers lift.
    private var finished = false

    /// `touches` are the fingers currently down, in normalized (0...1) trackpad coordinates.
    mutating func update(_ touches: [AnyHashable: CGPoint]) -> SwipeDirection? {
        if touches.count < 3 {
            reset()
            return nil
        }
        guard !finished else { return nil }
        if touches.count > 4 {
            finished = true
            isTracking = false
            return nil
        }
        guard touches.count == 4 else { return nil }

        // First sight of these four fingers (or one was swapped): measure from here.
        if !isTracking || Set(start.keys) != Set(touches.keys) {
            start = touches
            isTracking = true
            return nil
        }

        var dx: CGFloat = 0, dy: CGFloat = 0
        for (id, p) in touches {
            dx += p.x - start[id]!.x
            dy += p.y - start[id]!.y
        }
        dx /= 4
        dy /= 4

        if abs(dy) >= Self.threshold, abs(dy) >= abs(dx) {
            finished = true      // vertical: Mission Control / App Exposé
            return nil
        }
        guard abs(dx) >= Self.threshold, abs(dx) > abs(dy) * 1.5 else { return nil }
        finished = true
        return dx < 0 ? .left : .right
    }

    mutating func reset() {
        start = [:]
        isTracking = false
        finished = false
    }
}

/// Remembers a fixed left-to-right order for windows, because the on-screen
/// (front-to-back) order changes every time one is brought forward.
struct WindowOrder {
    private(set) var ids: [CGWindowID] = []

    /// `frontToBack` are the maximized windows, front one first.
    /// Swiping left goes to the next window, right to the previous one, wrapping around.
    mutating func target(frontToBack: [CGWindowID], direction: SwipeDirection) -> CGWindowID? {
        let known = Set(ids)
        ids += frontToBack.filter { !known.contains($0) }
        let present = Set(frontToBack)
        let ring = ids.filter { present.contains($0) }
        guard ring.count > 1, let front = frontToBack.first, let i = ring.firstIndex(of: front) else { return nil }
        let step = direction == .left ? 1 : ring.count - 1
        return ring[(i + step) % ring.count]
    }

    /// Forget windows that no longer exist.
    mutating func prune(existing: Set<CGWindowID>) {
        ids.removeAll { !existing.contains($0) }
    }
}

/// True when a window fills (nearly) all of the usable screen area. Looser than an exact
/// match because some apps, such as Terminal, only resize in whole rows and columns.
func fillsScreen(_ window: CGRect, _ usable: CGRect) -> Bool {
    let overlap = window.intersection(usable)
    guard !overlap.isNull else { return false }
    return overlap.width >= usable.width * 0.95 && overlap.height >= usable.height * 0.95
        && window.width <= usable.width + 6 && window.height <= usable.height + 6
}
