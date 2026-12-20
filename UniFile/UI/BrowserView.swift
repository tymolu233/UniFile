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
    @State private var displayedItems: [FileItem] = []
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
    @State private var query = ""
    @State private var infoItem: FileItem?
    @State private var pageSize = 200
    @State private var remainingSpace: Int64?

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
            if let remainingSpace, connection.kind == .localDocuments {
                Text(String(format: L10n.t("browser.remaining"), ByteCountFormatter.string(fromByteCount: remainingSpace, countStyle: .file)))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(Color(.secondarySystemBackground))
            }
        }
        .navigationTitle(current.isRoot ? (connection.kind == .localDocuments ? L10n.t("location.local") : connection.displayName) : current.name)
        .searchable(text: $query, prompt: L10n.t("action.search"))
        .toolbar { toolbar }
        .task(id: current) { await reload() }
        .refreshable { await reload() }
        .onChange(of: settings.listing) { _ in applyVisibleItems() }
        .onChange(of: query) { _ in applyVisibleItems() }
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
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                Task { await importFiles(urls) }
            }
        }
        .sheet(isPresented: Binding(get: { shareURL != nil }, set: { if !$0 { shareURL = nil } })) {
            if let shareURL {
                ActivityView(items: [shareURL])
            }
        }
        .sheet(item: $infoItem) { item in
            FileInfoView(
                item: item,
                path: current,
                locationName: connection.kind == .localDocuments ? L10n.t("location.local") : connection.displayName
            )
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
        List {
            ForEach(displayedItems) { item in
                row(item)
                    .onAppear { loadMoreIfNeeded(item) }
            }
        }
        .overlay {
            if visibleItems.isEmpty && !isLoading {
                Text(query.isEmpty ? L10n.t("empty.folder") : L10n.t("empty.search")).foregroundColor(.secondary)
            }
        }
    }

    private var iconGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))]) {
                ForEach(displayedItems) { item in
                    Button { open(item) } label: {
                        VStack {
                            Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : iconName(for: item))
                                .font(.largeTitle)
                            Text(item.displayName(showExtension: settings.listing.showExtensions))
                                .font(.caption)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .contextMenu { menu(for: item) }
                    .onAppear { loadMoreIfNeeded(item) }
                }
            }
            .padding()
        }
        .overlay {
            if visibleItems.isEmpty && !isLoading {
                Text(query.isEmpty ? L10n.t("empty.folder") : L10n.t("empty.search")).foregroundColor(.secondary)
            }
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
            Button(L10n.t("action.info")) { infoItem = item }
        }
    }

    private func label(_ item: FileItem) -> some View {
        HStack {
            Image(systemName: iconName(for: item))
            VStack(alignment: .leading) {
                Text(item.displayName(showExtension: settings.listing.showExtensions))
                HStack(spacing: 8) {
                    if let size = item.size, !item.isDirectory {
                        Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                    }
                    if let modified = item.modifiedAt {
                        Text(Self.shortDate.string(from: modified))
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .navigationBarTrailing) {
            Button(isSelecting ? L10n.t("action.done") : L10n.t("action.select")) { isSelecting.toggle(); selected.removeAll() }
            Menu {
                Button(L10n.t("action.newFolder")) { showNewFolder = true }
                Button(L10n.t("action.import")) { showImporter = true }
                if connection.kind != .localDocuments {
                    Button(L10n.t("action.upload")) { showImporter = true }
                }
                Button(settings.listing.iconView ? L10n.t("view.list") : L10n.t("view.icons")) {
                    settings.listing.iconView.toggle()
                }
                if isSelecting {
                    Button(L10n.t("action.copy")) { Task { await prepareDestination(.copy) } }
                    Button(L10n.t("action.move")) { Task { await prepareDestination(.move) } }
                    Button(L10n.t("action.zip")) { zipSelected() }
                    if connection.kind != .localDocuments {
                        Button(L10n.t("action.download")) { downloadSelected() }
                    }
                    Button(L10n.t("action.delete"), role: .destructive) { confirmDelete = true }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
    }

    @ViewBuilder
    private func menu(for item: FileItem) -> some View {
        Button(L10n.t("action.info")) { infoItem = item }
        if item.isPreviewable {
            Button(L10n.t("action.preview")) { Task { await model.preview(connection: connection, directory: current, item: item) } }
        }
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
        Button(L10n.t("action.zip")) {
            selected = [item.id]
            zipSelected()
        }
        if item.isArchive {
            Button(L10n.t("action.unzip")) { unzip(item) }
        }
        if connection.kind != .localDocuments {
            Button(L10n.t("action.download")) {
                selected = [item.id]
                downloadSelected()
            }
        }
        if !item.isDirectory {
            Button(L10n.t("action.share")) { Task { await share(item) } }
        }
        Button(L10n.t("action.delete"), role: .destructive) {
            selected = [item.id]
            confirmDelete = true
        }
    }

    private func iconName(for item: FileItem) -> String {
        if item.isDirectory { return "folder.fill" }
        if item.isVideo { return "film" }
        if item.isAudio { return "music.note" }
        if item.isImage { return "photo" }
        if item.isArchive { return "archivebox" }
        return "doc"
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
            unzip(item)
        } else if item.isPreviewable {
            Task { await model.preview(connection: connection, directory: current, item: item) }
        } else {
            infoItem = item
        }
    }

    private func reload() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let volume = try model.volume(for: connection)
            items = try await volume.list(path: current)
            remainingSpace = model.registry.remainingSpace(for: connection)
            applyVisibleItems()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func applyVisibleItems() {
        let snapshot = items
        let preferences = settings.listing
        let currentQuery = query
        Task {
            let listed = await Task.detached(priority: .userInitiated) {
                FileListing.apply(snapshot, preferences: preferences, query: currentQuery)
            }.value
            visibleItems = listed
            pageSize = 200
            displayedItems = Array(listed.prefix(pageSize))
        }
    }

    private func loadMoreIfNeeded(_ item: FileItem) {
        guard item.id == displayedItems.last?.id, displayedItems.count < visibleItems.count else { return }
        pageSize += 200
        displayedItems = Array(visibleItems.prefix(pageSize))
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
                let existing = Set((try await volume.list(path: folder)).map(\.name))
                var used = existing
                for item in targets {
                    let destName = folder.posixPath == current.posixPath ? FileName.duplicate(of: item, existing: used) : FileName.unique(item.name, existing: used)
                    used.insert(destName)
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

    private func copyItem(volume: VolumeProtocol, item: FileItem, from: VirtualPath, to: VirtualPath, destName: String) async throws {
        if destName == item.name {
            try await volume.copy(from: from, to: to, items: [item])
            return
        }
        try await copyRecursive(volume: volume, item: item, from: from, to: to, destName: destName)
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
            let renamed = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: renamed, withIntermediateDirectories: true)
            let staged = renamed.appendingPathComponent(destName)
            try FileManager.default.moveItem(at: temp, to: staged)
            try await volume.upload(path: to, localURL: staged)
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

    private func downloadSelected() {
        let targets = items.filter { selected.contains($0.id) && !$0.isDirectory }
        selected.removeAll()
        for item in targets {
            model.transfers.enqueue(kind: .download, title: item.name) { progress in
                let volume = try model.volume(for: connection)
                let destination = try FileTransfer.uniqueDestination(in: model.documentsURL, preferredName: item.name)
                try await FileTransfer.download(volume: volume, directory: current, item: item, to: destination, progress: progress)
                return destination.lastPathComponent
            }
        }
    }

    private func importFiles(_ urls: [URL]) async {
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let name = url.lastPathComponent
            let stagedDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: stagedDirectory, withIntermediateDirectories: true)
                let staged = stagedDirectory.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: staged.path) {
                    try FileManager.default.removeItem(at: staged)
                }
                try FileManager.default.copyItem(at: url, to: staged)
                model.transfers.enqueue(kind: .upload, title: name) { progress in
                    await progress(0)
                    let volume = try model.volume(for: connection)
                    try await volume.upload(path: current, localURL: staged)
                    await progress(1)
                    await reload()
                    try? FileManager.default.removeItem(at: stagedDirectory)
                    return name
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func unzip(_ item: FileItem) {
        model.transfers.enqueue(kind: .unzip, title: item.name) { progress in
            await progress(0.05)
            let volume = try model.volume(for: connection)
            if let archive = volume.localFileURL(path: current, item: item),
               let destination = volume.localDirectoryURL(path: current) {
                try ArchiveService.unzip(archiveURL: archive, to: destination)
            } else {
                let temp = FileManager.default.temporaryDirectory.appendingPathComponent(item.name)
                try await FileTransfer.download(volume: volume, directory: current, item: item, to: temp, progress: progress)
                let extractRoot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try ArchiveService.unzip(archiveURL: temp, to: extractRoot)
                try await uploadExtracted(extractRoot, to: current, volume: volume)
            }
            await progress(1)
            await reload()
            return item.name
        }
    }

    private func zipSelected() {
        let targets = items.filter { selected.contains($0.id) }
        guard !targets.isEmpty else { return }
        selected.removeAll()
        let archiveName = (targets.count == 1 ? targets[0].name : L10n.t("action.zip")) + ".zip"
        model.transfers.enqueue(kind: .zip, title: archiveName) { progress in
            await progress(0.05)
            let volume = try model.volume(for: connection)
            let staging = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: staging) }
            for item in targets {
                try await materialize(item, volume: volume, into: staging)
            }
            let archive = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".zip")
            try ArchiveService.zip(items: targets.map { staging.appendingPathComponent($0.name) }, to: archive)
            if let directory = volume.localDirectoryURL(path: current) {
                let destination = try FileTransfer.uniqueDestination(in: directory, preferredName: archiveName)
                try FileManager.default.moveItem(at: archive, to: destination)
                await progress(1)
                await reload()
                return destination.lastPathComponent
            }
            let existing = Set((try await volume.list(path: current)).map(\.name))
            let unique = FileName.unique(archiveName, existing: existing)
            let renamed = archive.deletingLastPathComponent().appendingPathComponent(unique)
            if FileManager.default.fileExists(atPath: renamed.path) {
                try FileManager.default.removeItem(at: renamed)
            }
            try FileManager.default.moveItem(at: archive, to: renamed)
            try await volume.upload(path: current, localURL: renamed)
            await progress(1)
            await reload()
            return unique
        }
    }

    private func materialize(_ item: FileItem, volume: VolumeProtocol, into directory: URL) async throws {
        let destination = directory.appendingPathComponent(item.name)
        if item.isDirectory {
            try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
            let children = try await volume.list(path: current.appending(item.name))
            for child in children {
                try await materialize(child, volume: volume, from: current.appending(item.name), into: destination)
            }
        } else if let local = volume.localFileURL(path: current, item: item) {
            try FileManager.default.copyItem(at: local, to: destination)
        } else {
            try await volume.download(path: current, item: item, to: destination)
        }
    }

    private func materialize(_ item: FileItem, volume: VolumeProtocol, from path: VirtualPath, into directory: URL) async throws {
        let destination = directory.appendingPathComponent(item.name)
        if item.isDirectory {
            try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
            let children = try await volume.list(path: path.appending(item.name))
            for child in children {
                try await materialize(child, volume: volume, from: path.appending(item.name), into: destination)
            }
        } else if let local = volume.localFileURL(path: path, item: item) {
            try FileManager.default.copyItem(at: local, to: destination)
        } else {
            try await volume.download(path: path, item: item, to: destination)
        }
    }

    private func validateDestination(_ folder: VirtualPath, items: [FileItem]) throws {
        for item in items where item.isDirectory {
            let source = current.appending(item.name)
            if folder.posixPath == source.posixPath || folder.posixPath.hasPrefix(source.posixPath + "/") {
                throw UniFileError.operationFailed(L10n.t("error.invalidDestination"))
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

    private static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()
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
            .navigationTitle(path.isRoot ? title : path.name)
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
