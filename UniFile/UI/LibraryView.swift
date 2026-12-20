import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var records: [PlaybackRecord] = []

    var body: some View {
        NavigationView {
            List {
                Section(L10n.t("library.continue")) {
                    ForEach(records.filter(\.isContinueWatching)) { record in
                        historyRow(record)
                    }
                }
                Section(L10n.t("library.history")) {
                    ForEach(records) { record in
                        historyRow(record)
                    }
                }
            }
            .overlay {
                if records.isEmpty {
                    Text(L10n.t("library.empty")).foregroundColor(.secondary)
                }
            }
            .navigationTitle(L10n.t("tab.library"))
            .onAppear(perform: reload)
            .onChange(of: model.playback?.id) { _ in reload() }
        }
        .navigationViewStyle(.stack)
    }

    private func historyRow(_ record: PlaybackRecord) -> some View {
        Button {
            open(record)
        } label: {
            VStack(alignment: .leading) {
                Text(record.title)
                ProgressView(value: min(max(record.progress, 0), 1))
            }
        }
    }

    private func reload() {
        records = (try? model.history.all()) ?? []
    }

    private func open(_ record: PlaybackRecord) {
        guard let connection = model.connectionStore.connection(id: record.locationId) else { return }
        let path = VirtualPath.parse(locationId: record.locationId, posixPath: record.virtualPath)
        let item = FileItem(id: record.itemId, name: path.name, kind: .file)
        Task {
            await model.play(connection: connection, directory: path.parent, item: item)
        }
    }
}
