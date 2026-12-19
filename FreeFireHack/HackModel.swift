import Foundation
import UIKit
import SwiftUI

@MainActor
class HackModel: ObservableObject {
    @Published var dylibPresent: Bool = false
    @Published var ffInstalled: Bool = false
    @Published var patched: Bool = false
    @Published var status: String = "Initializing..."
    @Published var log: [String] = []
    @Published var cfg: HackConfig = HackConfig()
    
    init() {
        refresh()
    }
    
    func addLog(_ message: String) {
        log.append(message)
        if log.count > 50 {
            log.removeFirst()
        }
    }
    
    func refresh() {
        addLog("Refreshing diagnostics...")
        let diagnostics = InjectorHelper.diagnostics()
        for d in diagnostics {
            addLog(d)
        }
        
        // Check dylib
        let app = Bundle.main
        let dylibPath = app.bundlePath + "/Payload/Hook.dylib"
        dylibPresent = FileManager.default.fileExists(atPath: dylibPath)
        
        // Check FF
        ffInstalled = InjectorHelper.freeFireBundleURL() != nil
        patched = InjectorHelper.freeFireHasOurDylib()
        
        if dylibPresent && patched {
            status = "Ready to inject"
        } else if !dylibPresent {
            status = "Payload missing. Build the dylib first."
        } else {
            status = "Free Fire not patched yet."
        }
        
        loadConfig()
        addLog("Diagnostics complete. Status: \(status)")
    }
    
    func loadConfig() {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        guard let docPath = paths.first else { return }
        let fileURL = docPath.appendingPathComponent("ffhack.json")
        
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(HackConfig.self, from: data) {
            cfg = decoded
            addLog("Config loaded successfully.")
        } else {
            addLog("No existing config found, using defaults.")
        }
    }
    
    func exportConfig() {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        guard let docPath = paths.first else { return }
        let fileURL = docPath.appendingPathComponent("ffhack.json")
        
        if let encoded = try? JSONEncoder().encode(cfg) {
            try? encoded.write(to: fileURL)
            
            // Also copy to pasteboard for the dylib to pick up
            let jsonStr = String(data: encoded, encoding: .utf8) ?? ""
            UIPasteboard.general.string = "FFHACKCFG:" + jsonStr
            
            addLog("Config exported and copied to pasteboard.")
        }
    }
    
    func pushToGame() {
        exportConfig()
        addLog("Settings pushed to game via pasteboard.")
    }
    
    func launch() {
        addLog("Attempting to launch Free Fire...")
        let success = InjectorHelper.openFreeFire()
        if success {
            addLog("Launch command sent.")
        } else {
            addLog("Failed to launch. Is Free Fire installed?")
        }
    }
}
