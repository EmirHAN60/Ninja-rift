import SwiftUI

@main
struct NinjaRiftApp: App {
    @StateObject private var model = GameModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ZStack {
                GameView(model: model).ignoresSafeArea()
                MenuView(model: model)
            }
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
            // A swipe down near an edge should dive, not open a system panel.
            .defersSystemGestures(on: .all)
            .onChange(of: phase) { _, new in
                model.setAwake(new == .active)
            }
            .task {
                model.prepareSound()
                model.startServices()
            }
        }
    }
}
