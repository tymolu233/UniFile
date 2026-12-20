import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        TabView(selection: $settings.lastTab) {
            FilesView()
                .tabItem { Label(L10n.t("tab.files"), systemImage: "folder") }
                .tag(0)
            LibraryView()
                .tabItem { Label(L10n.t("tab.library"), systemImage: "play.rectangle") }
                .tag(1)
            SettingsView()
                .tabItem { Label(L10n.t("tab.settings"), systemImage: "gear") }
                .tag(2)
        }
        .fullScreenCover(item: $model.playback) { session in
            PlayerScreen(session: session)
        }
        .sheet(isPresented: Binding(get: { model.previewURL != nil }, set: { if !$0 { model.previewURL = nil } })) {
            if let url = model.previewURL {
                PreviewSheet(url: url)
            }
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
