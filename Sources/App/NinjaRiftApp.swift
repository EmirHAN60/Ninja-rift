import SwiftUI

@main
struct NinjaRiftApp: App {
    var body: some Scene {
        WindowGroup {
            GameView()
                .ignoresSafeArea()
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                // A swipe down near an edge should dive, not open a system panel.
                .defersSystemGestures(on: .all)
        }
    }
}
