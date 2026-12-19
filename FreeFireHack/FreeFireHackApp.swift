import SwiftUI

@main
struct FFHackApp: App {
    @StateObject private var model = HackModel()
    var body: some Scene {
        WindowGroup { ContentView().environmentObject(model) }
    }
}
