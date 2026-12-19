import Foundation
import UIKit
import MachO

enum InjectorHelper {
    /// Is Free Fire installed, and is our dylib inside its bundle?
    static func freeFireBundleURL() -> URL? {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: "/private/var/containers/Bundle/Application")
        guard let dirs = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return nil }
        for d in dirs {
            if let apps = try? fm.contentsOfDirectory(at: d, includingPropertiesForKeys: nil) {
                for a in apps where a.pathExtension == "app" {
                    if let id = Bundle(url: a)?.bundleIdentifier,
                       id == "com.dts.freefireth" || id == "com.dts.freefiremax" {
                        return a
                    }
                }
            }
        }
        return nil
    }

    static func freeFireHasOurDylib() -> Bool {
        guard let app = freeFireBundleURL() else { return false }
        return FileManager.default.fileExists(atPath: app.path + "/Frameworks/Hook.dylib")
    }

    /// Opens Free Fire, preferring the private launch-services call (works even
    /// when the app registers no URL scheme), then falling back to URL schemes.
    static func openFreeFire() -> Bool {
        for id in ["com.dts.freefireth", "com.dts.freefiremax"] {
            guard let cls = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type else { break }
            let wsSel = Selector(("defaultWorkspace"))
            if cls.responds(to: wsSel), let ws = cls.perform(wsSel)?.takeUnretainedValue() {
                let sel = Selector(("openApplicationWithBundleID:"))
                if (ws as AnyObject).responds(to: sel) {
                    _ = (ws as AnyObject).perform(sel, with: id)
                    return true
                }
            }
        }
        for scheme in ["freefire://", "freefiremax://", "com.dts.freefireth://", "com.dts.freefiremax://"] {
            guard let url = URL(string: scheme) else { continue }
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                return true
            }
        }
        return false
    }

    static func diagnostics() -> [String] {
        var out: [String] = []
        let app = Bundle.main
        out.append("companion: \(app.bundleIdentifier ?? "?") \(app.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
        out.append("device: \(UIDevice.current.model) · iOS \(UIDevice.current.systemVersion)")
        out.append("arch: \(archName())")
        out.append("dylib in bundle: \(FileManager.default.fileExists(atPath: app.bundlePath + "/Payload/Hook.dylib") ? "yes" : "no")")
        if let ff = freeFireBundleURL() {
            out.append("free fire: \(ff.lastPathComponent)")
            out.append("free fire patched: \(freeFireHasOurDylib() ? "YES" : "no")")
        } else {
            out.append("free fire: not found")
        }
        out.append("documents: \(HackConfig.url.path)")
        return out
    }

    private static func archName() -> String {
        var info = utsname(); uname(&info)
        return withUnsafePointer(to: &info.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }
}
