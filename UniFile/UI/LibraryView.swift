import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var records: [PlaybackRecord] = []

    var body: some View {
        NavigationView {
            List {
                if !continueWatching.isEmpty {
                    Section(L10n.t("library.continue")) {
                        ForEach(continueWatching) { record in
                            historyRow(record)
                        }
                    }
                }
                Section(L10n.t("library.history")) {
                    ForEach(records) { record in
                        historyRow(record)
                    }
                    .onDelete(perform: delete)
                }
            }
            .overlay {
                if records.isEmpty {
                    Text(L10n.t("library.empty")).foregroundColor(.secondary)
                }
            }
            .navigationTitle(L10n.t("tab.library"))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !records.isEmpty {
                        Button(L10n.t("settings.clearHistory")) {
                            model.clearHistory()
                            reload()
                        }
                    }
                }
            }
            .onAppear(perform: reload)
            .onChange(of: model.playback?.id) { _ in reload() }
        }
        .navigationViewStyle(.stack)
    }

    private var continueWatching: [PlaybackRecord] {
        records.filter(\.isContinueWatching)
    }

    private func historyRow(_ record: PlaybackRecord) -> some View {
        Button {
            open(record)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(record.title)
                ProgressView(value: min(max(record.progress, 0), 1))
                Text(Self.dateFormatter.string(from: record.updatedAt))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func reload() {
        records = (try? model.history.all()) ?? []
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            try? model.history.delete(id: records[index].id)
        }
        reload()
    }

    private func open(_ record: PlaybackRecord) {
        guard let connection = model.connectionStore.connection(id: record.locationId) else { return }
        let path = VirtualPath.parse(locationId: record.locationId, posixPath: record.virtualPath)
        let item = FileItem(id: record.itemId, name: path.name, kind: .file)
        Task {
            await model.play(connection: connection, directory: path.parent, item: item)
        }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()
}
