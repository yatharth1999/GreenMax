import Cocoa
var failures = 0
func check(_ ok: Bool, _ name: String) { print(ok ? "ok   " : "FAIL ", name); if !ok { failures += 1 } }
func fingers(_ n: Int, _ dx: CGFloat = 0, _ dy: CGFloat = 0) -> [AnyHashable: CGPoint] {
    Dictionary(uniqueKeysWithValues: (0..<n).map { (AnyHashable($0), CGPoint(x: 0.3 + CGFloat($0) * 0.1 + dx, y: 0.5 + dy)) })
}
func run(_ frames: [[AnyHashable: CGPoint]]) -> [SwipeDirection] {
    var s = FourFingerSwipe(); return frames.compactMap { s.update($0) }
}
check(run([fingers(4), fingers(4, -0.04), fingers(4, -0.1)]) == [.left], "swipe left")
check(run([fingers(4), fingers(4, 0.1)]) == [.right], "swipe right")
check(run([fingers(4), fingers(4, -0.1), fingers(4, -0.3), fingers(3, -0.3), fingers(4, -0.5)]) == [.left], "one switch per swipe")
check(run([fingers(4), fingers(4, -0.1), [:], fingers(4), fingers(4, -0.1)]) == [.left, .left], "two swipes")
check(run([fingers(3), fingers(3, -0.3)]).isEmpty, "three fingers ignored")
check(run([fingers(5), fingers(5, -0.3), fingers(4, -0.3), fingers(4, -0.6)]).isEmpty, "five fingers ignored")
check(run([fingers(4), fingers(4, 0.02, 0.1), fingers(4, 0.3, 0.1)]).isEmpty, "vertical ignored")
check(run([fingers(2), fingers(3, -0.2), fingers(4, -0.2), fingers(4, -0.22)]).isEmpty, "late fourth finger doesn't jump")

var o = WindowOrder()
check(o.target(frontToBack: [1, 2, 3], direction: .left) == 2, "next")
check(o.target(frontToBack: [2, 1, 3], direction: .left) == 3, "next keeps order after raise")
check(o.target(frontToBack: [3, 2, 1], direction: .left) == 1, "wraps")
check(o.target(frontToBack: [1, 3, 2], direction: .right) == 3, "previous wraps")
check(o.target(frontToBack: [3, 1], direction: .right) == 1, "skips window that's gone")
check(o.target(frontToBack: [3], direction: .left) == nil, "single window")
check(o.target(frontToBack: [], direction: .left) == nil, "no windows")

let u = CGRect(x: 0, y: 33, width: 1512, height: 870)
check(fillsScreen(u, u), "exact fill")
check(fillsScreen(CGRect(x: 0, y: 33, width: 1508, height: 852), u), "terminal-style fill")
check(!fillsScreen(CGRect(x: 0, y: 33, width: 756, height: 870), u), "half tile rejected")
check(!fillsScreen(CGRect(x: 0, y: 0, width: 1512, height: 982), u), "real full screen rejected")

// The undocumented event fields must be readable without crashing.
let e = CGEvent(source: nil)!
for n: UInt32 in [110, 123, 132] { _ = e.getIntegerValueField(CGEventField(rawValue: n)!) }
e.type = CGEventType(rawValue: 29)!
check(NSEvent(cgEvent: e)?.type == .gesture, "gesture event converts, touches: \(NSEvent(cgEvent: e)?.allTouches().count ?? -1)")

print(failures == 0 ? "All tests passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
