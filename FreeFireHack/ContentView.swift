import SwiftUI

struct ContentView: View {
    @EnvironmentObject var model: HackModel
    @State private var showAdvanced = false

    var body: some View {
        NavigationStack {
            Form {
                Section("State") {
                    LabeledContent("Payload", value: model.dylibPresent ? "bundled" : "missing")
                    LabeledContent("Free Fire", value: model.ffInstalled ? "installed" : "not installed")
                    LabeledContent("Injection", value: model.patched ? "active" : "not patched")
                    Text(model.status).font(.footnote).foregroundStyle(.secondary)
                }

                Section("Visuals") {
                    Toggle("ESP", isOn: $model.cfg.esp)
                    Group {
                        Toggle("Boxes", isOn: $model.cfg.box)
                        Toggle("Health bars", isOn: $model.cfg.healthBar)
                        Toggle("Names", isOn: $model.cfg.names)
                        Toggle("Distance", isOn: $model.cfg.distance)
                        Toggle("Skeleton", isOn: $model.cfg.skeleton)
                    }.disabled(!model.cfg.esp)
                }

                Section("Aimbot") {
                    Toggle("Enable", isOn: $model.cfg.aimbot)
                    VStack(alignment: .leading) {
                        Text("FOV \(Int(model.cfg.fov)) px")
                        Slider(value: $model.cfg.fov, in: 40...700, step: 10)
                    }
                    VStack(alignment: .leading) {
                        Text("Smoothing \(model.cfg.smooth, specifier: "%.2f")")
                        Slider(value: $model.cfg.smooth, in: 0.05...1.0)
                    }
                    VStack(alignment: .leading) {
                        Text("Max distance \(Int(model.cfg.maxDistance)) m")
                        Slider(value: $model.cfg.maxDistance, in: 20...600, step: 10)
                    }
                }.disabled(!model.dylibPresent)

                Section {
                    Button("Apply settings to game", action: model.pushToGame)
                    Button("Launch Free Fire", action: model.launch)
                    Button("Re-run diagnostics", action: model.refresh)
                    Button("Write config file", action: model.exportConfig)
                }

                Section("Log") {
                    ForEach(model.log, id: \.self) { Text($0).font(.system(.caption, design: .monospaced)) }
                }

                Section {
                    DisclosureGroup("Advanced (names & bones)", isExpanded: $showAdvanced) {
                        TextField("Bone", text: $model.cfg.bone)
                        TextField("Player classes", text: Binding(
                            get: { model.cfg.playerClasses.joined(separator: ",") },
                            set: { model.cfg.playerClasses = $0.split(separator: ",").map(String.init) }))
                        TextField("Health fields", text: Binding(
                            get: { model.cfg.healthFields.joined(separator: ",") },
                            set: { model.cfg.healthFields = $0.split(separator: ",").map(String.init) }))
                        TextField("Team fields", text: Binding(
                            get: { model.cfg.teamFields.joined(separator: ",") },
                            set: { model.cfg.teamFields = $0.split(separator: ",").map(String.init) }))
                        TextField("Local-player fields", text: Binding(
                            get: { model.cfg.localFields.joined(separator: ",") },
                            set: { model.cfg.localFields = $0.split(separator: ",").map(String.init) }))
                    }
                }
            }
            .navigationTitle("FFHack 2.0")
            .onAppear(perform: model.refresh)
        }
    }
}
