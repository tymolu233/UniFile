import SwiftUI

@main
struct UniFileApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(model)
                .environmentObject(model.connectionStore)
                .environmentObject(model.settings)
                .onOpenURL { _ in
                    model.settings.lastTab = 0
                }
        }
    }
}
