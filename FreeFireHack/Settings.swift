import SwiftUI
import Foundation
import Combine
import UIKit

struct HackConfig: Codable, Equatable {
    // Combat
    var aimbot = false
    var autoFire = false
    var targetHead = true
    var aimFov: Double = 120
    var smooth: Double = 0.35
    var noRecoil = true
    var noSpread = false
    var recoilReduction: Double = 100
    var rapidFire = false
    var fireRate: Double = 5
    var magicBullet = false
    var throughWalls = false
    
    // Visuals
    var esp = true
    var box = true
    var skeleton = false
    var healthBar = true
    var names = true
    var distance = true
    var visCheck = false
    var chams = false
    var xray = false
    var enemyColorHex: String = "#FF0000"
    var radar = false
    var radarRange: Double = 200
    
    // Movement
    var speedHack = false
    var speedMultiplier: Double = 2.0
    var teleport = false
    var flyHack = false
    var flyHeight: Double = 10
    var godMode = false
    var infiniteAmmo = false
    
    // General
    var fov: Double = 240
    var maxDistance: Double = 300
    var bone = "Head"
    var playerClasses = ["Player", "Avatar", "PlayerEntity", "PlayerNetwork"]
    var healthFields = ["health", "hp", "m_Health", "Health"]
    var teamFields = ["team", "Team", "m_Team"]
    var localFields = ["isLocal", "IsLocal", "isLocalPlayer", "IsMainPlayer"]
    
    var enemyColor: Color {
        get { Color(hex: enemyColorHex) ?? .red }
        set { enemyColorHex = newValue.toHex() ?? "#FF0000" }
    }
    
    static let url = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ffhack.json")
    
    static func load() -> HackConfig {
        guard let d = try? Data(contentsOf: url),
              let c = try? JSONDecoder().decode(HackConfig.self, from: d) else { return .init() }
        return c
    }
    func save() {
        guard let d = try? JSONEncoder().encode(self) else { return }
        try? d.write(to: Self.url, options: .atomic)
    }
}

// Color hex extension
extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)
        let r = Double((rgb & 0xFF0000) >> 16) / 255.0
        let g = Double((rgb & 0x00FF00) >> 8) / 255.0
        let b = Double(rgb & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
    
    func toHex() -> String? {
        let uic = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uic.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

@MainActor
final class HackModel: ObservableObject {
    @Published var cfg = HackConfig.load() { didSet { cfg.save(); scheduleSync() } }
    @Published var status = "Idle"
    @Published var log: [String] = []
    @Published var dylibPresent = false
    @Published var ffInstalled = false
    @Published var patched = false
    
    private var syncTask: Task<Void, Never>?
    
    init() {
        refresh()
        cfg.save()
    }
    
    func refresh() {
        dylibPresent = FileManager.default.fileExists(
            atPath: Bundle.main.bundlePath + "/Frameworks/Hook.dylib")
        ffInstalled = InjectorHelper.freeFireBundleURL() != nil
            || UIApplication.shared.canOpenURL(URL(string: "freefire://")!)
        log = InjectorHelper.diagnostics()
        patched = InjectorHelper.freeFireHasOurDylib()
    }
    
    func launchGame() {
        refresh()
        guard ffInstalled || InjectorHelper.freeFireBundleURL() != nil else {
            status = "Free Fire is not installed"
            return
        }
        status = "Launching..."
        if InjectorHelper.openFreeFire() {
            status = patched ? "Launched (hook active)" : "Launched (not patched)"
        } else {
            status = "Failed to launch"
        }
    }
    
    func importIPA(url: URL) {
        status = "Importing IPA..."
        // Copy IPA to documents for processing
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dest = docs.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        try? FileManager.default.copyItem(at: url, to: dest)
        status = "IPA imported: \(url.lastPathComponent)"
        log.append("Imported IPA: \(url.lastPathComponent)")
    }
    
    func teleportToEnemy() {
        status = "Teleporting to nearest enemy..."
        // This would communicate with the dylib
        log.append("Teleport command sent")
    }
    
    func exportConfig() {
        cfg.save()
        status = "Config exported"
    }
    
    func pushToGame() {
        cfg.save()
        guard let d = try? JSONEncoder().encode(cfg),
              let json = String(data: d, encoding: .utf8) else {
            status = "Encode failed"; return
        }
        UIPasteboard.general.string = "FFHACKCFG:" + json
        status = "Config pushed to game"
    }
    
    private func scheduleSync() {
        syncTask?.cancel()
        syncTask = Task { try? await Task.sleep(nanoseconds: 400_000_000); self.cfg.save() }
    }
}
