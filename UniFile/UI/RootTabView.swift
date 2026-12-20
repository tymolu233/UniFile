import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        TabView {
            FilesView()
                .tabItem { Label(L10n.t("tab.files"), systemImage: "folder") }
            LibraryView()
                .tabItem { Label(L10n.t("tab.library"), systemImage: "play.rectangle") }
            SettingsView()
                .tabItem { Label(L10n.t("tab.settings"), systemImage: "gear") }
        }
        .fullScreenCover(item: $model.playback) { session in
            PlayerScreen(session: session)
        }
        .alert(L10n.t("error.generic"), isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}
