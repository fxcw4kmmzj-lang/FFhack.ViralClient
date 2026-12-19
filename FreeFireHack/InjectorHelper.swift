import Foundation
import UIKit

class InjectorHelper {
    static func launchFreeFire() {
        let bundleId = "com.dts.freefireth"
        if let workspaceClass = NSClassFromString("LSApplicationWorkspace") {
            let workspace = (workspaceClass as AnyObject).perform(Selector(("defaultWorkspace")))?.takeUnretainedValue()
            if let ws = workspace {
                let selector = Selector(("openApplicationWithBundleID:"))
                if ws.responds(to: selector) {
                    _ = ws.perform(selector, with: bundleId)
                    print("[FFHACK] Launched Free Fire via LSApplicationWorkspace")
                    return
                }
            }
        }
        // Fallback to URL scheme
        if let url = URL(string: "freefire://") {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            print("[FFHACK] Launched Free Fire via URL scheme")
        }
    }
}
