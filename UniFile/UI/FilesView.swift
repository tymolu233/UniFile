import SwiftUI

struct FilesView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var store: ConnectionStore
    @State private var adding: ConnectionKind?
    @State private var editing: Connection?

    var body: some View {
        NavigationView {
            List {
                ForEach(store.locations) { connection in
                    NavigationLink(destination: BrowserView(connection: connection, directory: VirtualPath(locationId: connection.id))) {
                        Label(connection.kind == .localDocuments ? L10n.t("location.local") : connection.displayName,
                              systemImage: icon(for: connection.kind))
                    }
                    .contextMenu {
                        if connection.kind != .localDocuments {
                            Button(L10n.t("action.edit")) { editing = connection }
                            Button(L10n.t("action.delete"), role: .destructive) { try? store.delete(connection) }
                        }
                    }
                }
                .onDelete(perform: delete)
            }
            .navigationTitle(L10n.t("tab.files"))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(L10n.t("action.addWebDAV")) { adding = .webdav }
                        Button(L10n.t("action.addSMB")) { adding = .smb }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $adding) { kind in
                AddConnectionView(kind: kind)
            }
            .sheet(item: $editing) { connection in
                AddConnectionView(kind: connection.kind, existing: connection)
            }
        }
        .navigationViewStyle(.stack)
    }

    private func icon(for kind: ConnectionKind) -> String {
        switch kind {
        case .localDocuments: return "internaldrive"
        case .webdav: return "externaldrive.connected.to.line.below"
        case .smb: return "server.rack"
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            let connection = store.locations[index]
            guard connection.kind != .localDocuments else { continue }
            try? store.delete(connection)
        }
    }
}

extension ConnectionKind: Identifiable {
    var id: String { rawValue }
}
