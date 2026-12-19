import Foundation
import Combine
import UIKit

/// Mirrors the dylib's ffhack.json. Written to Documents so the injected
/// tweak reads the same file the user edits here.
struct HackConfig: Codable, Equatable {
    var esp = true
    var aimbot = false
    var box = true
    var skeleton = false
    var healthBar = true
    var names = true
    var distance = true
    var fov: Double = 240
    var smooth: Double = 0.35
    var maxDistance: Double = 300
    var bone = "Head"
    var playerClasses = ["Player", "Avatar", "PlayerEntity", "PlayerNetwork"]
    var healthFields = ["health", "hp", "m_Health", "Health"]
    var teamFields = ["team", "Team", "m_Team"]
    var localFields = ["isLocal", "IsLocal", "isLocalPlayer", "IsMainPlayer"]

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
            atPath: Bundle.main.bundlePath + "/Payload/Hook.dylib")
        ffInstalled = InjectorHelper.freeFireBundleURL() != nil
            || UIApplication.shared.canOpenURL(URL(string: "freefire://")!)
        log = InjectorHelper.diagnostics()
        patched = InjectorHelper.freeFireHasOurDylib()
    }

    func launch() {
        refresh()
        guard ffInstalled || InjectorHelper.freeFireBundleURL() != nil else {
            status = "Free Fire is not installed on this device"
            return
        }
        status = "Launching…"
        if InjectorHelper.openFreeFire() {
            status = patched ? "Free Fire launched (hook loaded)"
                             : "Launched, but Free Fire is NOT patched — install the patched IPA"
        } else {
            status = "Could not open Free Fire"
        }
    }

    func exportConfig() {
        cfg.save()
        status = "Config written to Documents/ffhack.json"
    }

    /// Sends the current config to the game through the shared pasteboard;
    /// the dylib reads it at launch (apps are sandboxed from each other).
    func pushToGame() {
        cfg.save()
        guard let d = try? JSONEncoder().encode(cfg),
              let json = String(data: d, encoding: .utf8) else {
            status = "Could not encode config"; return
        }
        UIPasteboard.general.string = "FFHACKCFG:" + json
        status = "Settings sent — now press Launch Free Fire"
    }

    private func scheduleSync() {
        syncTask?.cancel()
        syncTask = Task { try? await Task.sleep(nanoseconds: 400_000_000); self.cfg.save() }
    }
}
