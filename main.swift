import Cocoa
import Foundation
import ObjectiveC.runtime

func logLine(_ msg: String) {
    let fmt = ISO8601DateFormatter()
    fmt.formatOptions = [.withInternetDateTime]
    let line = "\(fmt.string(from: Date())) \(msg)\n"
    fputs(line, stdout)
    fflush(stdout)
}

final class KeyboardBacklightGuard: @unchecked Sendable {
    private let client: AnyObject
    private let kbdID: UInt64 = 1
    private let restoreLevel: Float

    private typealias BoolGetter = @convention(c) (AnyObject, Selector, UInt64) -> Bool
    private typealias FloatGetter = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias FloatSetter = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool

    init?(restoreLevel: Float) {
        self.restoreLevel = max(0.05, min(1.0, restoreLevel))
        guard dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY) != nil,
              let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else {
            logLine("Failed to load CoreBrightness / KeyboardBrightnessClient")
            return nil
        }
        self.client = cls.init()
    }

    private func getBool(_ selName: String) -> Bool {
        let sel = Selector(selName)
        guard let method = class_getInstanceMethod(object_getClass(client), sel) else { return false }
        let imp = unsafeBitCast(method_getImplementation(method), to: BoolGetter.self)
        return imp(client, sel, kbdID)
    }

    private func getFloat(_ selName: String) -> Float {
        let sel = Selector(selName)
        guard let method = class_getInstanceMethod(object_getClass(client), sel) else { return -1 }
        let imp = unsafeBitCast(method_getImplementation(method), to: FloatGetter.self)
        return imp(client, sel, kbdID)
    }

    @discardableResult
    private func setBrightness(_ level: Float) -> Bool {
        let sel = Selector(("setBrightness:forKeyboard:"))
        guard let method = class_getInstanceMethod(object_getClass(client), sel) else { return false }
        let imp = unsafeBitCast(method_getImplementation(method), to: FloatSetter.self)
        return imp(client, sel, level, kbdID)
    }

    func checkAndRestore(reason: String) {
        let autoEnabled = getBool("isAutoBrightnessEnabledForKeyboard:")
        let saturated = getBool("isBacklightSaturatedOnKeyboard:")
        let suppressed = getBool("isBacklightSuppressedOnKeyboard:")
        let dimmed = getBool("isBacklightDimmedOnKeyboard:")
        let brightness = getFloat("brightnessForKeyboard:")

        if autoEnabled && !saturated && !suppressed && !dimmed && brightness <= 0.001 {
            let ok = setBrightness(restoreLevel)
            logLine("[\(reason)] Detected muted/zero backlight in low light (brightness=\(brightness)). Restored to \(Int(restoreLevel * 100))% (ok=\(ok))")
        } else if reason == "test" {
            logLine("[test] Healthy: auto=\(autoEnabled) saturated=\(saturated) suppressed=\(suppressed) dimmed=\(dimmed) brightness=\(String(format: "%.3f", brightness))")
        }
    }
}

let args = CommandLine.arguments
if args.contains("--help") || args.contains("-h") {
    print("""
    fix-kbd-backlight - macOS LaunchAgent guard for muted keyboard backlight in low light

    Usage:
      fix-kbd-backlight [--once] [--level <0.05-1.0>]

    Options:
      --once              Run a single check and exit
      --level <float>     Brightness level to restore when stuck at 0 (default: 0.50)
      -h, --help          Show this help message
    """)
    exit(0)
}

var restoreLevel: Float = 0.50
if let idx = args.firstIndex(of: "--level"), idx + 1 < args.count, let parsed = Float(args[idx + 1]) {
    restoreLevel = parsed
}

guard let guardObj = KeyboardBacklightGuard(restoreLevel: restoreLevel) else {
    exit(1)
}

if args.contains("--once") {
    guardObj.checkAndRestore(reason: "test")
    exit(0)
}

logLine("fix-kbd-backlight started (restoreLevel=\(Int(restoreLevel * 100))%)")

func scheduleCheck(after delay: TimeInterval, reason: String) {
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
        guardObj.checkAndRestore(reason: reason)
    }
}

// Check shortly after login to catch third-party helper startup races (e.g. AirBuddyHelper)
scheduleCheck(after: 5.0, reason: "login+5s")
scheduleCheck(after: 15.0, reason: "login+15s")

let wsCenter = NSWorkspace.shared.notificationCenter
wsCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
    scheduleCheck(after: 1.5, reason: "didWake")
}
wsCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in
    scheduleCheck(after: 1.5, reason: "screensDidWake")
}
wsCenter.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { _ in
    scheduleCheck(after: 1.5, reason: "sessionActive")
}

DistributedNotificationCenter.default().addObserver(
    forName: Notification.Name("com.apple.screenIsUnlocked"),
    object: nil,
    queue: .main
) { _ in
    scheduleCheck(after: 1.5, reason: "screenUnlocked")
}

RunLoop.main.run()
