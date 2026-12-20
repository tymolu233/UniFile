import SwiftUI

struct FileInfoView: View {
    let item: FileItem
    let path: VirtualPath
    let locationName: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section {
                    infoRow(L10n.t("info.name"), item.name)
                    infoRow(L10n.t("info.location"), locationName)
                    infoRow(L10n.t("info.path"), path.appending(item.name).posixPath)
                    infoRow(L10n.t("info.kind"), item.isDirectory ? L10n.t("info.folder") : L10n.t("info.file"))
                    if let size = item.size, !item.isDirectory {
                        infoRow(L10n.t("info.size"), ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                    }
                    if let modified = item.modifiedAt {
                        infoRow(L10n.t("info.modified"), Self.dateFormatter.string(from: modified))
                    }
                    if let created = item.createdAt {
                        infoRow(L10n.t("info.created"), Self.dateFormatter.string(from: created))
                    }
                }
            }
            .navigationTitle(L10n.t("action.info"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("action.done")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundColor(.secondary).multilineTextAlignment(.trailing)
        }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}
