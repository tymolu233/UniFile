import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        NavigationView {
            Form {
                Section(L10n.t("settings.files")) {
                    Toggle(L10n.t("settings.showHidden"), isOn: $settings.listing.showHiddenFiles)
                    Toggle(L10n.t("settings.showExtensions"), isOn: $settings.listing.showExtensions)
                    Picker(L10n.t("settings.sort"), selection: $settings.listing.sortKey) {
                        Text(L10n.t("sort.name")).tag(SortKey.name)
                        Text(L10n.t("sort.date")).tag(SortKey.date)
                        Text(L10n.t("sort.size")).tag(SortKey.size)
                        Text(L10n.t("sort.type")).tag(SortKey.type)
                    }
                    Toggle(L10n.t("settings.ascending"), isOn: $settings.listing.sortAscending)
                    Toggle(L10n.t("settings.foldersFirst"), isOn: $settings.listing.foldersFirst)
                }
                Section(L10n.t("settings.player")) {
                    Picker(L10n.t("settings.engine"), selection: $settings.playerEngine) {
                        Text(L10n.t("player.auto")).tag(PlayerEnginePreference.auto)
                        Text(L10n.t("player.system")).tag(PlayerEnginePreference.system)
                        Text(L10n.t("player.mpv")).tag(PlayerEnginePreference.mpv)
                    }
                    Button(L10n.t("settings.clearCache")) { model.clearCache() }
                    Button(L10n.t("settings.clearHistory"), role: .destructive) { model.clearHistory() }
                }
                Section(L10n.t("settings.about")) {
                    Text("UniFile 1.0")
                    Text("com.tymolu233.unifile")
                        .foregroundColor(.secondary)
                    Text(L10n.t("settings.languageHint"))
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle(L10n.t("tab.settings"))
        }
        .navigationViewStyle(.stack)
    }
}
