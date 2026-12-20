import SwiftUI

struct FilesView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var store: ConnectionStore
    @State private var adding: ConnectionKind?
    @State private var editing: Connection?
    @State private var showTransfers = false
    @State private var testingID: UUID?
    @State private var testMessage: String?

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
                            Button(L10n.t("action.testConnection")) { Task { await test(connection) } }
                            Button(L10n.t("action.edit")) { editing = connection }
                            Button(L10n.t("action.delete"), role: .destructive) { delete(connection) }
                        }
                    }
                }
                .onDelete(perform: delete)
            }
            .navigationTitle(L10n.t("tab.files"))
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showTransfers = true
                    } label: {
                        Image(systemName: model.transfers.activeCount > 0 ? "arrow.down.circle.fill" : "arrow.down.circle")
                    }
                    .accessibilityLabel(L10n.t("transfer.title"))
                }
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
            .sheet(isPresented: $showTransfers) {
                TransferListView(transfers: model.transfers)
            }
            .overlay {
                if testingID != nil { ProgressView() }
            }
            .alert(L10n.t("action.testConnection"), isPresented: Binding(get: { testMessage != nil }, set: { if !$0 { testMessage = nil } })) {
                Button("OK", role: .cancel) { testMessage = nil }
            } message: {
                Text(testMessage ?? "")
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
            delete(store.locations[index])
        }
    }

    private func delete(_ connection: Connection) {
        guard connection.kind != .localDocuments else { return }
        try? store.delete(connection)
        model.registry.invalidate(connection.id)
    }

    private func test(_ connection: Connection) async {
        testingID = connection.id
        defer { testingID = nil }
        do {
            try await model.testConnection(connection)
            testMessage = L10n.t("connection.testOK")
        } catch {
            testMessage = error.localizedDescription
        }
    }
}

extension ConnectionKind: Identifiable {
    var id: String { rawValue }
}
