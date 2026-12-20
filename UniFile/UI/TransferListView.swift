import SwiftUI

struct TransferListView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var transfers: TransferService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                if transfers.tasks.isEmpty {
                    Text(L10n.t("transfer.empty")).foregroundColor(.secondary)
                }
                ForEach(transfers.tasks) { task in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(task.title)
                            Spacer()
                            Text(label(for: task.state)).font(.caption).foregroundColor(.secondary)
                        }
                        if task.state == .running || task.state == .queued {
                            ProgressView(value: task.progress)
                        }
                        if let detail = task.detail, !detail.isEmpty {
                            Text(detail).font(.caption).foregroundColor(task.state == .failed ? .red : .secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(L10n.t("transfer.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("action.done")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("transfer.clear")) { transfers.clearFinished() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func label(for state: TransferState) -> String {
        switch state {
        case .queued: return L10n.t("transfer.queued")
        case .running: return L10n.t("transfer.running")
        case .succeeded: return L10n.t("transfer.succeeded")
        case .failed: return L10n.t("transfer.failed")
        }
    }
}
