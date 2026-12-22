// GreenMax — makes the green window button maximize (fill the screen)
// instead of entering macOS full screen. Click again to restore.
// Hold Shift while clicking to get the normal full-screen behaviour.
// Swipe left/right with four fingers to switch between maximized windows.

import Cocoa
import ApplicationServices
import ServiceManagement

// MARK: - Accessibility helpers

private func copyAttr(_ el: AXUIElement, _ attr: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, attr as CFString, &value) == .success else { return nil }
    return value
}

private func stringAttr(_ el: AXUIElement, _ attr: String) -> String? {
    copyAttr(el, attr) as? String
}

private func boolAttr(_ el: AXUIElement, _ attr: String) -> Bool? {
    (copyAttr(el, attr) as? NSNumber)?.boolValue
}

private func elementAttr(_ el: AXUIElement, _ attr: String) -> AXUIElement? {
    guard let v = copyAttr(el, attr), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
    return (v as! AXUIElement)
}

private func frame(of window: AXUIElement) -> CGRect? {
    guard let pv = copyAttr(window, kAXPositionAttribute), CFGetTypeID(pv) == AXValueGetTypeID(),
          let sv = copyAttr(window, kAXSizeAttribute), CFGetTypeID(sv) == AXValueGetTypeID() else { return nil }
    var p = CGPoint.zero, s = CGSize.zero
    AXValueGetValue(pv as! AXValue, .cgPoint, &p)
    AXValueGetValue(sv as! AXValue, .cgSize, &s)
    return CGRect(origin: p, size: s)
}

private func setFrame(_ window: AXUIElement, _ r: CGRect) {
    var p = r.origin, s = r.size
    guard let pv = AXValueCreate(.cgPoint, &p), let sv = AXValueCreate(.cgSize, &s) else { return }
    // Position, size, then position again: some apps clamp size to the space left at the old position.
    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, pv)
    AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sv)
    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, pv)
}

/// Usable area (minus menu bar and Dock) of the screen containing `point`,
/// in Accessibility coordinates (origin at top-left of the primary display).
private func visibleFrameAX(containing point: CGPoint) -> CGRect? {
    let screens = NSScreen.screens
    guard let primary = screens.first else { return nil }
    let primaryH = primary.frame.height
    let cocoaPt = CGPoint(x: point.x, y: primaryH - point.y)
    let screen = screens.first { NSMouseInRect(cocoaPt, $0.frame, false) } ?? NSScreen.main ?? primary
    let vf = screen.visibleFrame
    return CGRect(x: vf.minX, y: primaryH - vf.maxY, width: vf.width, height: vf.height)
}

private func roughlyEqual(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 6) -> Bool {
    abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance &&
    abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
}

// MARK: - Maximize / restore

final class Maximizer {
    private var savedFrames: [(window: AXUIElement, frame: CGRect)] = []

    func toggle(_ window: AXUIElement, clickPoint: CGPoint) {
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        NSRunningApplication(processIdentifier: pid)?.activate(options: [])
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)

        guard let current = frame(of: window) else { return }
        let center = CGPoint(x: current.midX, y: current.midY)
        guard let target = visibleFrameAX(containing: center) ?? visibleFrameAX(containing: clickPoint) else { return }

        let savedIndex = savedFrames.firstIndex { CFEqual($0.window, window) }

        if roughlyEqual(current, target) {
            // Already maximized: restore the previous size if we remember it.
            if let i = savedIndex {
                setFrame(window, savedFrames[i].frame)
                savedFrames.remove(at: i)
            }
        } else {
            if let i = savedIndex { savedFrames.remove(at: i) }
            savedFrames.append((window, current))
            if savedFrames.count > 100 { savedFrames.removeFirst(savedFrames.count - 100) }
            setFrame(window, target)
        }
    }
}

// MARK: - Switching between maximized windows

/// Private but long-stable call that links an Accessibility window to its window-server ID.
@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

final class WindowSwitcher {
    private var order = WindowOrder()

    private struct Window {
        let id: CGWindowID
        let pid: pid_t
    }

    /// Maximized windows on the display under the pointer, front one first.
    private func maximizedWindows() -> [Window] {
        guard let pointer = CGEvent(source: nil)?.location,
              let usable = visibleFrameAX(containing: pointer),
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let dict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict),
                  fillsScreen(bounds, usable) else { return nil }
            return Window(id: id, pid: pid)
        }
    }

    var canSwitch: Bool { maximizedWindows().count > 1 }

    func switchWindow(_ direction: SwipeDirection) {
        if let all = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]] {
            order.prune(existing: Set(all.compactMap { $0[kCGWindowNumber as String] as? CGWindowID }))
        }
        let windows = maximizedWindows()
        guard let id = order.target(frontToBack: windows.map(\.id), direction: direction),
              let target = windows.first(where: { $0.id == id }) else { return }
        focus(target)
    }

    private func focus(_ target: Window) {
        let app = AXUIElementCreateApplication(target.pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        let axWindows = copyAttr(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        let window = axWindows.first {
            var id: CGWindowID = 0
            return _AXUIElementGetWindow($0, &id) == .success && id == target.id
        }
        if let window { AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue) }
        AXUIElementSetAttributeValue(app, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        if let window { AXUIElementPerformAction(window, kAXRaiseAction as CFString) }
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let systemWide = AXUIElementCreateSystemWide()
    private let maximizer = Maximizer()
    private var statusItem: NSStatusItem!
    private var tap: CFMachPort?
    private var permissionTimer: Timer?
    private var swallowingClick = false

    private let switcher = WindowSwitcher()
    private var gestureTap: CFMachPort?
    private var swipe = FourFingerSwipe()
    /// Whether GreenMax (rather than macOS) handles the current four-finger contact.
    private var ownsGesture = false
    private var systemSwipe = SystemSwipe.none
    private enum SystemSwipe { case none, passing, swallowing }

    private var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "enabled") }
    }

    private var swipeEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "swipeEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "swipeEnabled") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AXUIElementSetMessagingTimeout(systemWide, 0.3)
        setupStatusItem()

        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(opts) {
            installTap()
            installGestureTap()
        } else {
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] t in
                guard AXIsProcessTrusted() else { return }
                t.invalidate()
                self?.installTap()
                self?.installGestureTap()
                self?.rebuildMenu()
            }
        }
    }

    // MARK: Event tap

    private func installTap() {
        guard tap == nil else { return }
        let mask: CGEventMask =
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.leftMouseUp.rawValue) |
            (1 << CGEventType.leftMouseDragged.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            let me = Unmanaged<AppDelegate>.fromOpaque(refcon!).takeUnretainedValue()
            return me.handle(type: type, event: event)
        }

        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                           place: .headInsertEventTap,
                                           options: .defaultTap,
                                           eventsOfInterest: mask,
                                           callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            NSLog("GreenMax: could not create event tap (Accessibility permission missing?)")
            return
        }
        tap = port
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)

        case .leftMouseDown:
            guard enabled, !event.flags.contains(.maskShift) else { break }
            let point = event.location
            if let window = greenButtonWindow(at: point) {
                swallowingClick = true
                DispatchQueue.main.async { [maximizer] in maximizer.toggle(window, clickPoint: point) }
                return nil
            }

        case .leftMouseDragged:
            if swallowingClick { return nil }

        case .leftMouseUp:
            if swallowingClick {
                swallowingClick = false
                return nil
            }

        default:
            break
        }
        return Unmanaged.passUnretained(event)
    }

    /// If `point` is over a window's green button, returns that window.
    private func greenButtonWindow(at point: CGPoint) -> AXUIElement? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &hit) == .success,
              let element = hit,
              let subrole = stringAttr(element, kAXSubroleAttribute),
              subrole == kAXFullScreenButtonSubrole || subrole == kAXZoomButtonSubrole,
              let window = elementAttr(element, kAXWindowAttribute) else { return nil }
        // A window already in real full screen: let the button exit full screen normally.
        if boolAttr(window, "AXFullScreen") == true { return nil }
        return window
    }

    // MARK: Four-finger swipe

    // Trackpad events that CGEventType has no names for.
    private static let gestureType = UInt32(NSEvent.EventType.gesture.rawValue)  // 29: finger positions
    private static let dockSwipeType: UInt32 = 30                                // macOS's own Spaces swipe

    /// Separate from the click tap, so a problem here cannot break the green button.
    private func installGestureTap() {
        guard gestureTap == nil else { return }
        let mask: CGEventMask = (1 << Self.gestureType) | (1 << Self.dockSwipeType)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            let me = Unmanaged<AppDelegate>.fromOpaque(refcon!).takeUnretainedValue()
            return me.handleGesture(type: type, event: event) ? nil : Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                           place: .headInsertEventTap,
                                           options: .defaultTap,
                                           eventsOfInterest: mask,
                                           callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            NSLog("GreenMax: could not create gesture tap")
            return
        }
        gestureTap = port
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    /// Returns true to hide the event from macOS.
    private func handleGesture(type: CGEventType, event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            swipe.reset()
            ownsGesture = false
            systemSwipe = .none
            if let gestureTap { CGEvent.tapEnable(tap: gestureTap, enable: true) }
            return false
        default:
            break
        }
        if type.rawValue == Self.dockSwipeType { return handleDockSwipe(event) }
        if type.rawValue == Self.gestureType { trackFingers(event) }
        return false
    }

    private func trackFingers(_ event: CGEvent) {
        guard swipeEnabled, let touches = NSEvent(cgEvent: event)?.allTouches(), !touches.isEmpty else { return }
        var down: [AnyHashable: CGPoint] = [:]
        for t in touches where !t.isResting && !t.phase.isDisjoint(with: .touching) {
            down[AnyHashable(t.identity as! NSObject)] = t.normalizedPosition
        }

        let wasTracking = swipe.isTracking
        let direction = swipe.update(down)
        if swipe.isTracking && !wasTracking {
            // Leave the swipe to macOS if it already started one, or there is nothing to switch to.
            ownsGesture = systemSwipe != .passing && switcher.canSwitch
        }
        if let direction, ownsGesture, systemSwipe != .passing {
            DispatchQueue.main.async { [switcher] in switcher.switchWindow(direction) }
        }
        if !swipe.isTracking { ownsGesture = false }
        // All fingers up: never let a missed "ended" event block later swipes.
        if down.isEmpty, systemSwipe == .passing { systemSwipe = .none }
    }

    /// Without this, a four-finger swipe would also move between Spaces.
    private func handleDockSwipe(_ event: CGEvent) -> Bool {
        // Undocumented event fields: 110 = gesture kind (23 is a Dock swipe),
        // 123 = axis (1 is horizontal), 132 = phase (1 began, 4 ended, 8 cancelled).
        func field(_ n: UInt32) -> Int64 { event.getIntegerValueField(CGEventField(rawValue: n)!) }
        guard field(110) == 23, field(123) == 1 else { return false }
        let phase = field(132)
        if phase == 1 || systemSwipe == .none {
            systemSwipe = ownsGesture ? .swallowing : .passing
        }
        let swallow = systemSwipe == .swallowing
        if phase == 4 || phase == 8 { systemSwipe = .none }
        return swallow
    }

    // MARK: Menu bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right",
                                   accessibilityDescription: "GreenMax")
        }
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        let title = NSMenuItem(title: "GreenMax", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)

        let trusted = AXIsProcessTrusted()
        if !trusted {
            let warn = NSMenuItem(title: "⚠︎ Needs Accessibility permission", action: nil, keyEquivalent: "")
            warn.isEnabled = false
            menu.addItem(warn)
            menu.addItem(item("Open Accessibility Settings…", #selector(openAccessibilitySettings)))
        }
        menu.addItem(.separator())

        let toggle = item("Green Button Maximizes", #selector(toggleEnabled))
        toggle.state = enabled ? .on : .off
        menu.addItem(toggle)

        let swipeItem = item("Four-Finger Swipe Switches Windows", #selector(toggleSwipe))
        swipeItem.state = swipeEnabled ? .on : .off
        menu.addItem(swipeItem)

        let login = item("Start at Login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        let hint = NSMenuItem(title: "Tip: Shift-click green for real full screen", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)

        menu.addItem(.separator())
        menu.addItem(item("Quit GreenMax", #selector(quit)))
        statusItem.menu = menu
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        return i
    }

    @objc private func toggleEnabled() {
        enabled.toggle()
        rebuildMenu()
    }

    @objc private func toggleSwipe() {
        swipeEnabled.toggle()
        swipe.reset()
        ownsGesture = false
        rebuildMenu()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change Start at Login"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        rebuildMenu()
    }

    @objc private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
