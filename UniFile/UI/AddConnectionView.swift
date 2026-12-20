import SwiftUI

struct AddConnectionView: View {
    @EnvironmentObject private var store: ConnectionStore
    @Environment(\.dismiss) private var dismiss

    let kind: ConnectionKind
    var existing: Connection? = nil

    @State private var displayName = ""
    @State private var host = ""
    @State private var port = ""
    @State private var path = "/"
    @State private var share = ""
    @State private var domain = ""
    @State private var username = ""
    @State private var password = ""
    @State private var useTLS = true
    @State private var allowInsecureTLS = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            Form {
                TextField("显示名", text: $displayName)
                TextField("主机", text: $host)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if kind == .webdav {
                    TextField("端口", text: $port)
                        .keyboardType(.numberPad)
                    TextField("路径", text: $path)
                    Toggle("HTTPS", isOn: $useTLS)
                    Toggle("允许自签证书", isOn: $allowInsecureTLS)
                } else {
                    TextField("共享名", text: $share)
                    TextField("域", text: $domain)
                }
                TextField("用户名", text: $username)
                    .textInputAutocapitalization(.never)
                SecureField(existing == nil ? "密码" : "密码（留空则保持不变）", text: $password)
                if let errorMessage {
                    Text(errorMessage).foregroundColor(.red)
                }
            }
            .navigationTitle(existing == nil
                             ? (kind == .webdav ? L10n.t("action.addWebDAV") : L10n.t("action.addSMB"))
                             : "编辑连接")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("action.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("action.save"), action: save)
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear(perform: populate)
    }

    private func populate() {
        if port.isEmpty { port = useTLS ? "443" : "80" }
        guard let existing else { return }
        displayName = existing.displayName
        password = (try? store.password(for: existing)) ?? ""
        switch existing.metadata {
        case .webdav(let metadata):
            host = metadata.host
            port = String(metadata.port)
            path = metadata.path
            username = metadata.username
            useTLS = metadata.useTLS
            allowInsecureTLS = metadata.allowInsecureTLS
        case .smb(let metadata):
            host = metadata.host
            share = metadata.share
            domain = metadata.domain
            username = metadata.username
        case .localDocuments:
            break
        }
    }

    private func save() {
        let id = existing?.id ?? UUID()
        let name = displayName.isEmpty ? host : displayName
        var secret = password
        if secret.isEmpty, let existing {
            secret = (try? store.password(for: existing)) ?? ""
        }
        do {
            if kind == .webdav {
                let metadata = WebDAVMetadata(
                    host: host,
                    port: Int(port) ?? (useTLS ? 443 : 80),
                    useTLS: useTLS,
                    path: path,
                    username: username,
                    allowInsecureTLS: allowInsecureTLS
                )
                let connection = Connection(id: id, displayName: name, kind: .webdav, credentialRef: "conn.\(id.uuidString)", metadata: .webdav(metadata))
                try store.save(connection, password: secret)
            } else {
                let metadata = SMBMetadata(host: host, share: share, domain: domain, username: username)
                let connection = Connection(id: id, displayName: name, kind: .smb, credentialRef: "conn.\(id.uuidString)", metadata: .smb(metadata))
                try store.save(connection, password: secret)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
