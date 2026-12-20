import SwiftUI
import UniformTypeIdentifiers

struct BrowserView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var settings: SettingsStore

    let connection: Connection
    let directory: VirtualPath
    @State private var current: VirtualPath

    @State private var items: [FileItem] = []
    @State private var visibleItems: [FileItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selected: Set<String> = []
    @State private var isSelecting = false
    @State private var renameTarget: FileItem?
    @State private var renameText = ""
    @State private var folderName = ""
    @State private var showNewFolder = false
    @State private var showImporter = false
    @State private var confirmDelete = false
    @State private var shareURL: URL?
    @State private var destinationMode: DestinationMode?
    @State private var destinationPath = VirtualPath(locationId: Connection.localDocumentsID)

    init(connection: Connection, directory: VirtualPath) {
        self.connection = connection
        self.directory = directory
        _current = State(initialValue: directory)
    }

    private enum DestinationMode: Identifiable {
        case copy, move
        var id: String { String(describing: self) }
    }

    var body: some View {
        VStack(spacing: 0) {
            breadcrumb
            Group {
                if settings.listing.iconView {
                    iconGrid
                } else {
                    listView
                }
            }
        }
        .navigationTitle(current.isRoot ? (connection.kind == .localDocuments ? L10n.t("location.local") : connection.displayName) : current.name)
        .toolbar { toolbar }
        .task(id: current) { await reload() }
        .refreshable { await reload() }
        .onChange(of: settings.listing) { _ in applyVisibleItems() }
        .alert(L10n.t("action.newFolder"), isPresented: $showNewFolder) {
            TextField(L10n.t("action.newFolder"), text: $folderName)
            Button(L10n.t("action.save")) { Task { await createFolder() } }
            Button(L10n.t("action.cancel"), role: .cancel) {}
        }
        .alert(L10n.t("action.rename"), isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) {
            TextField(L10n.t("action.rename"), text: $renameText)
            Button(L10n.t("action.save")) { Task { await rename() } }
            Button(L10n.t("action.cancel"), role: .cancel) { renameTarget = nil }
        }
        .alert(L10n.t("action.delete"), isPresented: $confirmDelete) {
            Button(L10n.t("action.delete"), role: .destructive) { Task { await deleteSelected() } }
            Button(L10n.t("action.cancel"), role: .cancel) {}
        } message: {
            Text(L10n.t("action.confirmDelete"))
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                Task { await upload(url) }
            }
        }
        .sheet(isPresented: Binding(get: { shareURL != nil }, set: { if !$0 { shareURL = nil } })) {
            if let shareURL {
                ActivityView(items: [shareURL])
            }
        }
        .sheet(item: $destinationMode) { mode in
            DestinationPickerView(
                connection: connection,
                path: $destinationPath,
                title: mode == .copy ? L10n.t("action.copy") : L10n.t("action.move"),
                onCancel: { destinationMode = nil },
                onChoose: { folder in
                    Task { await applyDestination(mode, folder: folder) }
                }
            )
        }
        .overlay {
            if isLoading { ProgressView() }
        }
        .alert(L10n.t("error.generic"), isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var breadcrumb: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                Button(connection.kind == .localDocuments ? L10n.t("location.local") : connection.displayName) {
                    current = VirtualPath(locationId: connection.id)
                }
                .font(.caption)
                ForEach(Array(current.components.enumerated()), id: \.offset) { index, component in
                    Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
                    Button(component) {
                        current = VirtualPath(locationId: connection.id, components: Array(current.components.prefix(index + 1)))
                    }
                    .font(.caption)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
        .background(Color(.secondarySystemBackground))
    }

    private var listView: some View {
        List(visibleItems) { item in
            row(item)
        }
        .overlay {
            if visibleItems.isEmpty && !isLoading {
                Text(L10n.t("empty.folder")).foregroundColor(.secondary)
            }
        }
    }

    private var iconGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))]) {
                ForEach(visibleItems) { item in
                    Button { open(item) } label: {
                        VStack {
                            Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : (item.isDirectory ? "folder.fill" : "doc"))
                                .font(.largeTitle)
                            Text(item.displayName(showExtension: settings.listing.showExtensions))
                                .font(.caption)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .contextMenu { menu(for: item) }
                }
            }
            .padding()
        }
    }

    @ViewBuilder
    private func row(_ item: FileItem) -> some View {
        HStack {
            if isSelecting {
                Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                    .onTapGesture { toggle(item) }
            }
            Button { open(item) } label: { label(item) }
        }
        .contextMenu { menu(for: item) }
        .swipeActions {
            Button(L10n.t("action.delete"), role: .destructive) {
                selected = [item.id]
                confirmDelete = true
            }
            Button(L10n.t("action.rename")) {
                renameTarget = item
                renameText = item.name
            }
        }
    }

    private func label(_ item: FileItem) -> some View {
        HStack {
            Image(systemName: item.isDirectory ? "folder.fill" : (item.isVideo ? "film" : "doc"))
            VStack(alignment: .leading) {
                Text(item.displayName(showExtension: settings.listing.showExtensions))
                if let size = item.size, !item.isDirectory {
                    Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarTrailing) {
            Button(isSelecting ? L10n.t("action.done") : L10n.t("action.select")) { isSelecting.toggle(); selected.removeAll() }
            Menu {
                Button(L10n.t("action.newFolder")) { showNewFolder = true }
                if connection.kind != .localDocuments {
                    Button(L10n.t("action.upload")) { showImporter = true }
                }
                Button(settings.listing.iconView ? L10n.t("view.list") : L10n.t("view.icons")) {
                    settings.listing.iconView.toggle()
                }
                if isSelecting {
                    Button(L10n.t("action.copy")) { Task { await prepareDestination(.copy) } }
                    Button(L10n.t("action.move")) { Task { await prepareDestination(.move) } }
                    Button(L10n.t("action.delete"), role: .destructive) { confirmDelete = true }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
    }

    @ViewBuilder
    private func menu(for item: FileItem) -> some View {
        Button(L10n.t("action.rename")) {
            renameTarget = item
            renameText = item.name
        }
        Button(L10n.t("action.copy")) {
            selected = [item.id]
            Task { await prepareDestination(.copy) }
        }
        Button(L10n.t("action.move")) {
            selected = [item.id]
            Task { await prepareDestination(.move) }
        }
        if item.isArchive {
            Button(L10n.t("action.unzip")) { Task { await unzip(item) } }
        }
        if connection.kind != .localDocuments {
            Button(L10n.t("action.download")) { Task { await download(item) } }
        }
        if !item.isDirectory {
            Button(L10n.t("action.share")) { Task { await share(item) } }
        }
        Button(L10n.t("action.delete"), role: .destructive) {
            selected = [item.id]
            confirmDelete = true
        }
    }

    private func toggle(_ item: FileItem) {
        if selected.contains(item.id) { selected.remove(item.id) } else { selected.insert(item.id) }
    }

    private func open(_ item: FileItem) {
        if isSelecting { toggle(item); return }
        if item.isDirectory {
            current = current.appending(item.name)
            return
        }
        if item.isVideo || item.isAudio {
            Task { await model.play(connection: connection, directory: current, item: item) }
        } else if item.isArchive {
            Task { await unzip(item) }
        }
    }

    private func reload() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let volume = try model.volume(for: connection)
            items = try await volume.list(path: current)
            applyVisibleItems()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func applyVisibleItems() {
        visibleItems = FileListing.apply(items, preferences: settings.listing)
    }

    private func createFolder() async {
        do {
            let volume = try model.volume(for: connection)
            try await volume.createDirectory(path: current, name: folderName)
            folderName = ""
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func rename() async {
        guard let item = renameTarget else { return }
        do {
            let volume = try model.volume(for: connection)
            try await volume.rename(path: current, item: item, to: renameText)
            renameTarget = nil
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteSelected() async {
        do {
            let volume = try model.volume(for: connection)
            let targets = items.filter { selected.contains($0.id) }
            try await volume.delete(path: current, items: targets)
            selected.removeAll()
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func prepareDestination(_ mode: DestinationMode) async {
        destinationPath = VirtualPath(locationId: connection.id)
        destinationMode = mode
    }

    private func applyDestination(_ mode: DestinationMode, folder: VirtualPath) async {
        do {
            let volume = try model.volume(for: connection)
            let targets = items.filter { selected.contains($0.id) }
            try validateDestination(folder, items: targets)
            switch mode {
            case .copy:
                for item in targets {
                    let destName = folder.posixPath == current.posixPath ? duplicateName(for: item) : item.name
                    try await copyItem(volume: volume, item: item, from: current, to: folder, destName: destName)
                }
            case .move:
                if folder.posixPath != current.posixPath {
                    try await volume.move(from: current, to: folder, items: targets)
                }
            }
            destinationMode = nil
            selected.removeAll()
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func duplicateName(for item: FileItem) -> String {
        if item.isDirectory { return "\(item.name) copy" }
        let base = (item.name as NSString).deletingPathExtension
        let ext = (item.name as NSString).pathExtension
        return ext.isEmpty ? "\(base) copy" : "\(base) copy.\(ext)"
    }

    private func copyItem(volume: VolumeProtocol, item: FileItem, from: VirtualPath, to: VirtualPath, destName: String) async throws {
        if destName == item.name {
            try await volume.copy(from: from, to: to, items: [item])
            return
        }
        let existing = try await volume.list(path: to)
        if existing.contains(where: { $0.name == item.name }) {
            try await copyRecursive(volume: volume, item: item, from: from, to: to, destName: destName)
            return
        }
        try await volume.copy(from: from, to: to, items: [item])
        try await volume.rename(
            path: to,
            item: FileItem(id: item.name, name: item.name, kind: item.kind),
            to: destName
        )
    }

    private func copyRecursive(volume: VolumeProtocol, item: FileItem, from: VirtualPath, to: VirtualPath, destName: String) async throws {
        if item.isDirectory {
            try await volume.createDirectory(path: to, name: destName)
            let children = try await volume.list(path: from.appending(item.name))
            for child in children {
                try await copyRecursive(volume: volume, item: child, from: from.appending(item.name), to: to.appending(destName), destName: child.name)
            }
        } else {
            let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "-" + destName)
            try await volume.download(path: from, item: item, to: temp)
            let renamed = FileManager.default.temporaryDirectory.appendingPathComponent(destName)
            if FileManager.default.fileExists(atPath: renamed.path) {
                try FileManager.default.removeItem(at: renamed)
            }
            try FileManager.default.moveItem(at: temp, to: renamed)
            try await volume.upload(path: to, localURL: renamed)
        }
    }

    private func share(_ item: FileItem) async {
        do {
            let volume = try model.volume(for: connection)
            if let local = volume.localFileURL(path: current, item: item) {
                shareURL = local
            } else {
                let destination = FileManager.default.temporaryDirectory.appendingPathComponent(item.name)
                try await volume.download(path: current, item: item, to: destination)
                shareURL = destination
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func download(_ item: FileItem) async {
        do {
            let volume = try model.volume(for: connection)
            let destination = model.documentsURL.appendingPathComponent(item.name)
            try await volume.download(path: current, item: item, to: destination)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func upload(_ url: URL) async {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let volume = try model.volume(for: connection)
            try await volume.upload(path: current, localURL: url)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func unzip(_ item: FileItem) async {
        do {
            let volume = try model.volume(for: connection)
            if let archive = volume.localFileURL(path: current, item: item),
               let destination = volume.localDirectoryURL(path: current) {
                try ArchiveService.unzip(archiveURL: archive, to: destination)
            } else {
                let temp = FileManager.default.temporaryDirectory.appendingPathComponent(item.name)
                try await volume.download(path: current, item: item, to: temp)
                let extractRoot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try ArchiveService.unzip(archiveURL: temp, to: extractRoot)
                try await uploadExtracted(extractRoot, to: current, volume: volume)
            }
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func validateDestination(_ folder: VirtualPath, items: [FileItem]) throws {
        for item in items where item.isDirectory {
            let source = current.appending(item.name)
            if folder.posixPath == source.posixPath || folder.posixPath.hasPrefix(source.posixPath + "/") {
                throw UniFileError.operationFailed("不能复制或移动到自身内部")
            }
        }
    }

    private func uploadExtracted(_ root: URL, to path: VirtualPath, volume: VolumeProtocol) async throws {
        let contents = try FileManager.default.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        )
        for url in contents {
            let isDirectory = (try url.resourceValues(forKeys: [.isDirectoryKey])).isDirectory == true
            if isDirectory {
                do {
                    try await volume.createDirectory(path: path, name: url.lastPathComponent)
                } catch {
                    let existing = try await volume.list(path: path)
                    guard existing.contains(where: { $0.name == url.lastPathComponent && $0.isDirectory }) else { throw error }
                }
                try await uploadExtracted(url, to: path.appending(url.lastPathComponent), volume: volume)
            } else {
                try await volume.upload(path: path, localURL: url)
            }
        }
    }
}

private struct DestinationPickerView: View {
    @EnvironmentObject private var model: AppModel
    let connection: Connection
    @Binding var path: VirtualPath
    let title: String
    let onCancel: () -> Void
    let onChoose: (VirtualPath) -> Void

    @State private var folders: [FileItem] = []
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            List {
                Button(L10n.t("action.chooseFolder")) { onChoose(path) }
                if !path.isRoot {
                    Button(L10n.t("action.parentFolder")) { path = path.parent }
                }
                ForEach(folders) { folder in
                    Button(folder.name) { path = path.appending(folder.name) }
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("action.cancel"), action: onCancel)
                }
            }
            .task(id: path) { await reload() }
            .alert(L10n.t("error.generic"), isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .navigationViewStyle(.stack)
    }

    private func reload() async {
        do {
            let volume = try model.volume(for: connection)
            folders = try await volume.list(path: path).filter(\.isDirectory)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
