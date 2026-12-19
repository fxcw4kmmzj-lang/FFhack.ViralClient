import SwiftUI

struct ContentView: View {
    @StateObject private var model = HackModel()
    @State private var selectedTab: Int = 0
    @State private var showIPAPicker = false
    @State private var importedIPA: URL?
    
    var body: some View {
        ZStack {
            // Premium animated gradient background
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 0.05, green: 0.05, blue: 0.12),
                    Color(red: 0.12, green: 0.08, blue: 0.22),
                    Color(red: 0.08, green: 0.05, blue: 0.18)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            // Subtle grid pattern overlay
            GeometryReader { geo in
                Path { path in
                    let spacing: CGFloat = 40
                    var x: CGFloat = 0
                    while x < geo.size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: geo.size.height))
                        x += spacing
                    }
                    var y: CGFloat = 0
                    while y < geo.size.height {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                        y += spacing
                    }
                }
                .stroke(Color.white.opacity(0.03), lineWidth: 0.5)
            }
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Premium Header
                HeaderView(status: model.status, dylibPresent: model.dylibPresent, patched: model.patched)
                
                // Tab Content
                TabView(selection: $selectedTab) {
                    CombatView(model: model)
                        .tag(0)
                    VisualsView(model: model)
                        .tag(1)
                    MovementView(model: model)
                        .tag(2)
                    SettingsView(model: model, showIPAPicker: $showIPAPicker, importedIPA: $importedIPA)
                        .tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                
                // Premium Tab Bar
                PremiumTabBar(selectedTab: $selectedTab)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showIPAPicker) {
            IPAPickerView(importedIPA: $importedIPA) { url in
                model.importIPA(url: url)
            }
        }
    }
}

// MARK: - Header
struct HeaderView: View {
    let status: String
    let dylibPresent: Bool
    let patched: Bool
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("FFHACK")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(red: 0.95, green: 0.3, blue: 0.6), Color(red: 0.6, green: 0.3, blue: 0.95)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    Text("v2.0 Premium")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                        .tracking(2)
                }
                Spacer()
                HStack(spacing: 8) {
                    StatusDot(color: dylibPresent ? .green : .red, label: "DYLIB")
                    StatusDot(color: patched ? .green : .orange, label: "HOOK")
                }
            }
            
            // Status Bar
            HStack {
                Image(systemName: "circle.fill")
                    .font(.system(size: 6))
                    .foregroundColor(status.contains("launched") ? .green : .orange)
                Text(status)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white.opacity(0.05))
            )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }
}

struct StatusDot: View {
    let color: Color
    let label: String
    var body: some View {
        VStack(spacing: 2) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .shadow(color: color, radius: 4)
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.5))
        }
    }
}

// MARK: - Premium Tab Bar
struct TabBarButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(isSelected ? Color(red: 0.95, green: 0.3, blue: 0.6) : .white.opacity(0.4))
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(isSelected ? .white : .white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            LinearGradient(
                colors: [Color(red: 0.95, green: 0.3, blue: 0.6).opacity(0.15), Color(red: 0.6, green: 0.3, blue: 0.95).opacity(0.15)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .opacity(isSelected ? 1.0 : 0.0)
        )
    }
}

struct PremiumTabBar: View {
    @Binding var selectedTab: Int
    
    var body: some View {
        HStack(spacing: 0) {
            TabBarButton(title: "Combat", icon: "crosshair", isSelected: selectedTab == 0)
                .onTapGesture { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { selectedTab = 0 } }
            
            TabBarButton(title: "Visuals", icon: "eye", isSelected: selectedTab == 1)
                .onTapGesture { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { selectedTab = 1 } }
            
            TabBarButton(title: "Move", icon: "figure.run", isSelected: selectedTab == 2)
                .onTapGesture { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { selectedTab = 2 } }
            
            TabBarButton(title: "Config", icon: "gearshape", isSelected: selectedTab == 3)
                .onTapGesture { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { selectedTab = 3 } }
        }
        .background(
            Rectangle()
                .fill(Color.black.opacity(0.4))
                .overlay(
                    Rectangle()
                        .frame(height: 0.5)
                        .foregroundColor(.white.opacity(0.1))
                        .offset(y: -10),
                    alignment: .top
                )
        )
    }
}

// MARK: - Combat Tab
struct CombatView: View {
    @ObservedObject var model: HackModel
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ModuleCard(title: "AIMBOT", icon: "crosshair.fill", color: .red) {
                    ToggleSwitch(label: "Enable Aimbot", isOn: $model.cfg.aimbot)
                    ToggleSwitch(label: "Auto Fire", isOn: $model.cfg.autoFire)
                    ToggleSwitch(label: "Target Head", isOn: $model.cfg.targetHead)
                    SliderSetting(label: "FOV", value: $model.cfg.aimFov, min: 50, max: 300, suffix: "°")
                    SliderSetting(label: "Smooth", value: $model.cfg.smooth, min: 0.1, max: 1.0, suffix: "x")
                }
                
                ModuleCard(title: "NO RECOIL", icon: "scope", color: .orange) {
                    ToggleSwitch(label: "No Recoil", isOn: $model.cfg.noRecoil)
                    ToggleSwitch(label: "No Spread", isOn: $model.cfg.noSpread)
                    SliderSetting(label: "Recoil Reduction", value: $model.cfg.recoilReduction, min: 0, max: 100, suffix: "%")
                }
                
                ModuleCard(title: "RAPID FIRE", icon: "bolt.fill", color: .yellow) {
                    ToggleSwitch(label: "Enable Rapid Fire", isOn: $model.cfg.rapidFire)
                    SliderSetting(label: "Fire Rate", value: $model.cfg.fireRate, min: 1, max: 20, suffix: "x")
                }
                
                ModuleCard(title: "MAGIC BULLET", icon: "sparkles", color: .purple) {
                    ToggleSwitch(label: "Enable Magic Bullet", isOn: $model.cfg.magicBullet)
                    ToggleSwitch(label: "Through Walls", isOn: $model.cfg.throughWalls)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
    }
}

// MARK: - Visuals Tab
struct VisualsView: View {
    @ObservedObject var model: HackModel
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ModuleCard(title: "ESP", icon: "eye.fill", color: .blue) {
                    ToggleSwitch(label: "Enable ESP", isOn: $model.cfg.esp)
                    ToggleSwitch(label: "Show Boxes", isOn: $model.cfg.box)
                    ToggleSwitch(label: "Show Skeleton", isOn: $model.cfg.skeleton)
                    ToggleSwitch(label: "Show Health Bar", isOn: $model.cfg.healthBar)
                    ToggleSwitch(label: "Show Names", isOn: $model.cfg.names)
                    ToggleSwitch(label: "Show Distance", isOn: $model.cfg.distance)
                    ToggleSwitch(label: "Visibility Check", isOn: $model.cfg.visCheck)
                }
                
                ModuleCard(title: "CHAMS", icon: "person.fill", color: .cyan) {
                    ToggleSwitch(label: "Enable Chams", isOn: $model.cfg.chams)
                    ToggleSwitch(label: "X-Ray Mode", isOn: $model.cfg.xray)
                    ColorPicker("Enemy Color", selection: $model.cfg.enemyColor, supportsOpacity: false)
                        .padding(.top, 8)
                }
                
                ModuleCard(title: "RADAR", icon: "dot.radiowaves.left.and.right", color: .green) {
                    ToggleSwitch(label: "Enable Radar", isOn: $model.cfg.radar)
                    SliderSetting(label: "Radar Range", value: $model.cfg.radarRange, min: 50, max: 500, suffix: "m")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
    }
}

// MARK: - Movement Tab
struct MovementView: View {
    @ObservedObject var model: HackModel
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ModuleCard(title: "SPEED HACK", icon: "figure.run", color: .mint) {
                    ToggleSwitch(label: "Enable Speed Hack", isOn: $model.cfg.speedHack)
                    SliderSetting(label: "Speed Multiplier", value: $model.cfg.speedMultiplier, min: 1.0, max: 5.0, suffix: "x")
                }
                
                ModuleCard(title: "TELEPORT", icon: "location.fill", color: .pink) {
                    ToggleSwitch(label: "Enable Teleport", isOn: $model.cfg.teleport)
                    Button(action: { model.teleportToEnemy() }) {
                        HStack {
                            Image(systemName: "location.north.line.fill")
                            Text("Teleport to Nearest Enemy")
                        }
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                colors: [Color(red: 0.95, green: 0.3, blue: 0.6), Color(red: 0.6, green: 0.3, blue: 0.95)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(10)
                    }
                    .padding(.top, 8)
                }
                
                ModuleCard(title: "FLY HACK", icon: "airplane", color: .indigo) {
                    ToggleSwitch(label: "Enable Fly", isOn: $model.cfg.flyHack)
                    SliderSetting(label: "Fly Height", value: $model.cfg.flyHeight, min: 1, max: 100, suffix: "m")
                }
                
                ModuleCard(title: "GOD MODE", icon: "shield.fill", color: .red) {
                    ToggleSwitch(label: "Enable God Mode", isOn: $model.cfg.godMode)
                    ToggleSwitch(label: "Infinite Ammo", isOn: $model.cfg.infiniteAmmo)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
    }
}

// MARK: - Settings Tab
struct SettingsView: View {
    @ObservedObject var model: HackModel
    @Binding var showIPAPicker: Bool
    @Binding var importedIPA: URL?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // IPA Import Section
                ModuleCard(title: "IPA MANAGER", icon: "square.and.arrow.down.fill", color: .purple) {
                    VStack(spacing: 12) {
                        if let url = importedIPA {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text(url.lastPathComponent)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Spacer()
                            }
                        } else {
                            HStack {
                                Image(systemName: "doc.fill")
                                    .foregroundColor(.white.opacity(0.5))
                                Text("No IPA imported")
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundColor(.white.opacity(0.5))
                                Spacer()
                            }
                        }
                        
                        Button(action: { showIPAPicker = true }) {
                            HStack {
                                Image(systemName: "square.and.arrow.down")
                                Text("Import Free Fire IPA")
                            }
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    colors: [Color(red: 0.4, green: 0.3, blue: 0.95), Color(red: 0.6, green: 0.3, blue: 0.95)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(10)
                        }
                        
                        Button(action: { model.launchGame() }) {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("Launch Free Fire")
                            }
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    colors: [Color(red: 0.95, green: 0.3, blue: 0.6), Color(red: 0.95, green: 0.5, blue: 0.3)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(10)
                        }
                    }
                }
                
                ModuleCard(title: "CONFIG", icon: "slider.horizontal.3", color: .blue) {
                    Button(action: { model.exportConfig() }) {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Export Config")
                        }
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(8)
                    }
                    
                    Button(action: { model.pushToGame() }) {
                        HStack {
                            Image(systemName: "arrow.right.circle.fill")
                            Text("Push Config to Game")
                        }
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(8)
                    }
                }
                
                // Diagnostics
                if !model.log.isEmpty {
                    ModuleCard(title: "DIAGNOSTICS", icon: "terminal.fill", color: .gray) {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(model.log, id: \.self) { line in
                                Text(line)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
        }
    }
}

// MARK: - Reusable Components
struct ModuleCard<Content: View>: View {
    let title: String
    let icon: String
    let color: Color
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(color)
                    .frame(width: 32, height: 32)
                    .background(color.opacity(0.15))
                    .cornerRadius(8)
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .tracking(1)
                Spacer()
            }
            
            content()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }
}

struct ToggleSwitch: View {
    let label: String
    @Binding var isOn: Bool
    
    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(Color(red: 0.95, green: 0.3, blue: 0.6))
        }
        .padding(.vertical, 4)
    }
}

struct SliderSetting: View {
    let label: String
    @Binding var value: Double
    let min: Double
    let max: Double
    let suffix: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                Text("\(Int(value))\(suffix)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 0.95, green: 0.3, blue: 0.6))
            }
            Slider(value: $value, in: min...max)
                .tint(Color(red: 0.95, green: 0.3, blue: 0.6))
        }
        .padding(.vertical, 4)
    }
}

// MARK: - IPA Picker
struct IPAPickerView: View {
    @Binding var importedIPA: URL?
    let onImport: (URL) -> Void
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack {
                Text("Select Free Fire IPA")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding()
                
                // In a real app, use UIDocumentPickerViewController
                // For now, show instructions
                VStack(spacing: 16) {
                    Image(systemName: "doc.fill.badge.plus")
                        .font(.system(size: 60))
                        .foregroundColor(Color(red: 0.95, green: 0.3, blue: 0.6))
                    
                    Text("Place your Free Fire IPA in the app's Documents folder")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    
                    Button("I've placed the IPA") {
                        // Scan documents directory for .ipa files
                        if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                            let files = try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: nil)
                            if let ipa = files?.first(where: { $0.pathExtension == "ipa" }) {
                                importedIPA = ipa
                                onImport(ipa)
                                dismiss()
                            }
                        }
                    }
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.95, green: 0.3, blue: 0.6), Color(red: 0.6, green: 0.3, blue: 0.95)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(12)
                }
                
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.05, green: 0.05, blue: 0.12).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundColor(.white.opacity(0.7))
                }
            }
        }
    }
}
