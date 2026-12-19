import Foundation
import UIKit

class InjectorHelper {
    private static let ffBundleId = "com.dts.freefireth"
    private static let dylibName = "Hook.dylib"

    /// Returns the URL of the installed Free Fire app bundle, or nil.
    static func freeFireBundleURL() -> URL? {
        // LSApplicationWorkspace is private; use it via selectors.
        guard let wsClass = NSClassFromString("LSApplicationWorkspace") else { return nil }
        let ws = (wsClass as AnyObject).perform(Selector(("defaultWorkspace")))?.takeUnretainedValue()
        guard let workspace = ws else { return nil }

        // -[LSApplicationWorkspace allInstalledApplications] -> [LSApplicationProxy]
        guard let apps = workspace.perform(Selector(("allInstalledApplications")))?.takeUnretainedValue() as? [AnyObject] else { return nil }

        for app in apps {
            guard let bundleId = app.perform(Selector(("bundleIdentifier")))?.takeUnretainedValue() as? String,
                  bundleId == ffBundleId else { continue }
            if let url = app.perform(Selector(("bundleURL")))?.takeUnretainedValue() as? URL {
                return url
            }
        }
        return nil
    }

    /// Returns a list of diagnostic strings describing the current state.
    static func diagnostics() -> [String] {
        var lines: [String] = []
        lines.append("Companion app: \(Bundle.main.bundleIdentifier ?? "unknown")")
        lines.append("Bundle path: \(Bundle.main.bundlePath)")

        let dylibPath = Bundle.main.bundlePath + "/Frameworks/\(dylibName)"
        let payloadPath = Bundle.main.bundlePath + "/Payload/\(dylibName)"
        let fm = FileManager.default
        lines.append("Frameworks/Hook.dylib exists: \(fm.fileExists(atPath: dylibPath))")
        lines.append("Payload/Hook.dylib exists: \(fm.fileExists(atPath: payloadPath))")

        if let url = freeFireBundleURL() {
            lines.append("Free Fire installed at: \(url.path)")
            let ffDylib = url.path + "/Frameworks/\(dylibName)"
            lines.append("Free Fire has Hook.dylib: \(fm.fileExists(atPath: ffDylib))")
        } else {
            lines.append("Free Fire is NOT installed (or LSApplicationWorkspace unavailable)")
        }

        lines.append("canOpenURL freefire://: \(UIApplication.shared.canOpenURL(URL(string: "freefire://")!))")
        return lines
    }

    /// Returns true if the installed Free Fire app bundle contains our Hook.dylib.
    static func freeFireHasOurDylib() -> Bool {
        guard let url = freeFireBundleURL() else { return false }
        let path = url.path + "/Frameworks/\(dylibName)"
        return FileManager.default.fileExists(atPath: path)
    }

    /// Opens Free Fire. Returns true on success.
    @discardableResult
    static func openFreeFire() -> Bool {
        // Try LSApplicationWorkspace first (works on jailbroken / entitled devices)
        if let wsClass = NSClassFromString("LSApplicationWorkspace") {
            let ws = (wsClass as AnyObject).perform(Selector(("defaultWorkspace")))?.takeUnretainedValue()
            if let workspace = ws {
                let sel = Selector(("openApplicationWithBundleID:"))
                if workspace.responds(to: sel) {
                    let ok = workspace.perform(sel, with: ffBundleId)?.takeUnretainedValue() as? Bool ?? false
                    if ok {
                        print("[FFHACK] Launched Free Fire via LSApplicationWorkspace")
                        return true
                    }
                }
            }
        }
        // Fallback: URL scheme
        if let url = URL(string: "freefire://") {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            print("[FFHACK] Launched Free Fire via URL scheme")
            return true
        }
        print("[FFHACK] Could not launch Free Fire")
        return false
    }
}
