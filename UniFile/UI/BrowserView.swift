import SwiftUI
import UniformTypeIdentifiers

struct BrowserView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var settings: SettingsStore

    let connection: Connection
    let directory: VirtualPath

    @State private var items: [FileItem] = []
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
        .navigationTitle(directory.isRoot ? (connection.kind == .localDocuments ? L10n.t("location.local") : connection.displayName) : directory.name)
        .toolbar { toolbar }
        .task { await reload() }
        .refreshable { await reload() }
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
        .overlay {
            if isLoading { ProgressView() }
        }
        .alert(L10n.t("error.generic"), isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var visibleItems: [FileItem] {
        FileListing.apply(items, preferences: settings.listing)
    }

    private var breadcrumb: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                Text(connection.kind == .localDocuments ? L10n.t("location.local") : connection.displayName)
                    .font(.caption)
                ForEach(Array(directory.components.enumerated()), id: \.offset) { _, component in
                    Image(systemName: "chevron.right").font(.caption2).foregroundColor(.secondary)
                    Text(component).font(.caption)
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
                            Image(systemName: item.isDirectory ? "folder.fill" : "doc")
                                .font(.largeTitle)
                            Text(item.displayName(showExtension: settings.listing.showExtensions))
                                .font(.caption)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity)
                    }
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
            if item.isDirectory {
                NavigationLink(destination: BrowserView(connection: connection, directory: directory.appending(item.name))) {
                    label(item)
                }
            } else {
                Button { open(item) } label: { label(item) }
            }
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
            Button(isSelecting ? "完成" : "选择") { isSelecting.toggle(); selected.removeAll() }
            Menu {
                Button(L10n.t("action.newFolder")) { showNewFolder = true }
                if connection.kind != .localDocuments {
                    Button(L10n.t("action.upload")) { showImporter = true }
                }
                Button(settings.listing.iconView ? "列表" : "图标") {
                    settings.listing.iconView.toggle()
                }
                if isSelecting {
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
        Button(L10n.t("action.copy")) { Task { await copyItem(item) } }
        Button(L10n.t("action.move")) { Task { await moveItemToParent(item) } }
        if item.isArchive {
            Button(L10n.t("action.unzip")) { Task { await unzip(item) } }
        }
        if connection.kind != .localDocuments {
            Button(L10n.t("action.download")) { Task { await download(item) } }
        } else if !item.isDirectory {
            Button("分享") { Task { await share(item) } }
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
        if item.isDirectory { return }
        if item.isVideo || item.isAudio {
            Task { await model.play(connection: connection, directory: directory, item: item) }
        } else if item.isArchive {
            Task { await unzip(item) }
        }
    }

    private func reload() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let volume = try model.volume(for: connection)
            items = try await volume.list(path: directory)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func createFolder() async {
        do {
            let volume = try model.volume(for: connection)
            try await volume.createDirectory(path: directory, name: folderName)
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
            try await volume.rename(path: directory, item: item, to: renameText)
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
            try await volume.delete(path: directory, items: targets)
            selected.removeAll()
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func copyItem(_ item: FileItem) async {
        do {
            let volume = try model.volume(for: connection)
            let copyName: String
            if item.isDirectory {
                copyName = "\(item.name) copy"
            } else {
                let base = (item.name as NSString).deletingPathExtension
                let ext = (item.name as NSString).pathExtension
                copyName = ext.isEmpty ? "\(base) copy" : "\(base) copy.\(ext)"
            }
            try await copyRecursive(volume: volume, item: item, from: directory, to: directory, destName: copyName)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func moveItemToParent(_ item: FileItem) async {
        guard !directory.isRoot else { return }
        do {
            let volume = try model.volume(for: connection)
            try await volume.move(from: directory, to: directory.parent, items: [item])
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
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
            if let local = volume as? LocalVolume {
                shareURL = try local.fileURL(path: directory, item: item)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func download(_ item: FileItem) async {
        do {
            let volume = try model.volume(for: connection)
            let destination = model.documentsURL.appendingPathComponent(item.name)
            try await volume.download(path: directory, item: item, to: destination)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func upload(_ url: URL) async {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let volume = try model.volume(for: connection)
            try await volume.upload(path: directory, localURL: url)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func unzip(_ item: FileItem) async {
        do {
            let volume = try model.volume(for: connection)
            let temp = FileManager.default.temporaryDirectory.appendingPathComponent(item.name)
            try await volume.download(path: directory, item: item, to: temp)
            let folder = (item.name as NSString).deletingPathExtension
            if connection.kind == .localDocuments, let local = volume as? LocalVolume {
                let destination = try local.fileURL(path: directory, item: FileItem(id: folder, name: folder, kind: .directory))
                try ArchiveService.unzip(archiveURL: temp, to: destination)
            } else {
                let destination = model.documentsURL.appendingPathComponent(folder, isDirectory: true)
                try ArchiveService.unzip(archiveURL: temp, to: destination)
            }
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
