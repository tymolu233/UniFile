import Foundation

final class WebDAVVolume: NSObject, VolumeProtocol, URLSessionDelegate, @unchecked Sendable {
    let locationId: UUID
    let displayName: String
    let capabilities: VolumeCapabilities = [.list, .read, .write, .randomAccess]

    private let metadata: WebDAVMetadata
    private let password: String
    private let injectedSession: URLSession?
    private lazy var ownedSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private var session: URLSession { injectedSession ?? ownedSession }

    init(connection: Connection, metadata: WebDAVMetadata, password: String, session: URLSession? = nil) {
        self.locationId = connection.id
        self.displayName = connection.displayName
        self.metadata = metadata
        self.password = password
        self.injectedSession = session
        super.init()
    }

    func list(path: VirtualPath) async throws -> [FileItem] {
        var request = try makeRequest(path: path, method: "PROPFIND")
        request.setValue("1", forHTTPHeaderField: "Depth")
        request.setValue("application/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("""
        <?xml version="1.0" encoding="utf-8"?>
        <d:propfind xmlns:d="DAV:">
          <d:prop>
            <d:displayname/>
            <d:resourcetype/>
            <d:getcontentlength/>
            <d:getlastmodified/>
            <d:creationdate/>
          </d:prop>
        </d:propfind>
        """.utf8)
        let (data, response) = try await session.data(for: request)
        try throwIfNeeded(response)
        let parsed = try WebDAVParser().parse(data)
        let current = normalize(path: path)
        return parsed.compactMap { entry in
            let hrefPath = normalizeHref(entry.href)
            guard isDirectChild(hrefPath, of: current) else { return nil }
            guard !entry.name.isEmpty, entry.name != ".", entry.name != ".." else { return nil }
            return FileItem(
                id: entry.name,
                name: entry.name,
                kind: entry.isDirectory ? .directory : .file,
                size: entry.size,
                modifiedAt: entry.modifiedAt,
                createdAt: entry.createdAt
            )
        }
    }

    func metadata(path: VirtualPath, item: FileItem) async throws -> FileMetadata {
        var request = try makeRequest(path: childPath(of: path, item: item), method: "PROPFIND")
        request.setValue("0", forHTTPHeaderField: "Depth")
        request.setValue("application/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("""
        <?xml version="1.0" encoding="utf-8"?>
        <d:propfind xmlns:d="DAV:">
          <d:prop>
            <d:resourcetype/>
            <d:getcontentlength/>
            <d:getlastmodified/>
            <d:creationdate/>
          </d:prop>
        </d:propfind>
        """.utf8)
        let (data, response) = try await session.data(for: request)
        try throwIfNeeded(response)
        let parsed = try WebDAVParser().parse(data)
        let match = parsed.first { $0.name == item.name } ?? parsed.first
        return FileMetadata(
            size: match?.size ?? item.size,
            modifiedAt: match?.modifiedAt ?? item.modifiedAt,
            createdAt: match?.createdAt ?? item.createdAt,
            isDirectory: match?.isDirectory ?? item.isDirectory
        )
    }

    func read(path: VirtualPath, item: FileItem, range: ByteRange?) async throws -> Data {
        var request = try makeRequest(path: childPath(of: path, item: item), method: "GET")
        if let range {
            request.setValue(range.httpHeaderValue, forHTTPHeaderField: "Range")
        }
        let (data, response) = try await session.data(for: request)
        try throwIfNeeded(response, allowed: [200, 206])
        return data
    }

    func createDirectory(path: VirtualPath, name: String) async throws {
        let request = try makeRequest(path: path.appending(name), method: "MKCOL")
        let (_, response) = try await session.data(for: request)
        try throwIfNeeded(response, allowed: [200, 201, 204])
    }

    func delete(path: VirtualPath, items: [FileItem]) async throws {
        for item in items {
            let request = try makeRequest(path: childPath(of: path, item: item), method: "DELETE")
            let (_, response) = try await session.data(for: request)
            try throwIfNeeded(response, allowed: [200, 202, 204])
        }
    }

    func rename(path: VirtualPath, item: FileItem, to newName: String) async throws {
        try await moveItem(from: childPath(of: path, item: item), to: path.appending(newName))
    }

    func move(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws {
        for item in items {
            try await moveItem(from: childPath(of: from, item: item), to: to.appending(item.name))
        }
    }

    func copy(from: VirtualPath, to: VirtualPath, items: [FileItem]) async throws {
        for item in items {
            var request = try makeRequest(path: childPath(of: from, item: item), method: "COPY")
            request.setValue(try url(for: to.appending(item.name)).absoluteString, forHTTPHeaderField: "Destination")
            request.setValue("T", forHTTPHeaderField: "Overwrite")
            let (_, response) = try await session.data(for: request)
            try throwIfNeeded(response, allowed: [200, 201, 204])
        }
    }

    func upload(path: VirtualPath, localURL: URL) async throws {
        let request = try makeRequest(path: path.appending(localURL.lastPathComponent), method: "PUT")
        let (_, response) = try await session.upload(for: request, fromFile: localURL)
        try throwIfNeeded(response, allowed: [200, 201, 204])
    }

    func download(path: VirtualPath, item: FileItem, to localURL: URL) async throws {
        let request = try makeRequest(path: childPath(of: path, item: item), method: "GET")
        let (tempURL, response) = try await session.download(for: request)
        try throwIfNeeded(response, allowed: [200, 206])
        if FileManager.default.fileExists(atPath: localURL.path) {
            try FileManager.default.removeItem(at: localURL)
        }
        try FileManager.default.moveItem(at: tempURL, to: localURL)
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           metadata.allowInsecureTLS,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }

    private func moveItem(from: VirtualPath, to: VirtualPath) async throws {
        var request = try makeRequest(path: from, method: "MOVE")
        request.setValue(try url(for: to).absoluteString, forHTTPHeaderField: "Destination")
        request.setValue("T", forHTTPHeaderField: "Overwrite")
        let (_, response) = try await session.data(for: request)
        try throwIfNeeded(response, allowed: [200, 201, 204])
    }

    private func makeRequest(path: VirtualPath, method: String) throws -> URLRequest {
        var request = URLRequest(url: try url(for: path))
        request.httpMethod = method
        if !metadata.username.isEmpty {
            let token = Data("\(metadata.username):\(password)".utf8).base64EncodedString()
            request.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func url(for path: VirtualPath) throws -> URL {
        var components = URLComponents()
        components.scheme = metadata.useTLS ? "https" : "http"
        components.host = metadata.host
        if metadata.port != (metadata.useTLS ? 443 : 80) {
            components.port = metadata.port
        }
        let base = metadata.path.split(separator: "/").map(String.init)
        let joined = (base + path.components).map { $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? $0 }
        components.percentEncodedPath = "/" + joined.joined(separator: "/")
        guard let url = components.url else {
            throw UniFileError.invalidConnection(L10n.t("error.invalidWebDAV"))
        }
        return url
    }

    private func normalize(path: VirtualPath) -> String {
        let base = metadata.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let parts = ([base].filter { !$0.isEmpty } + path.components)
        return "/" + parts.joined(separator: "/")
    }

    private func normalizeHref(_ href: String) -> String {
        let raw: String
        if let url = URL(string: href), !url.path.isEmpty {
            raw = url.path
        } else {
            raw = href
        }
        if raw.count > 1, raw.hasSuffix("/") {
            return String(raw.dropLast())
        }
        return raw
    }

    private func throwIfNeeded(_ response: URLResponse, allowed: [Int] = [200, 207]) throws {
        guard let http = response as? HTTPURLResponse else {
            throw UniFileError.network(L10n.t("error.invalidWebDAVResponse"))
        }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw UniFileError.authExpired
        }
        guard allowed.contains(http.statusCode) else {
            throw UniFileError.network(String(format: L10n.t("error.webdavStatus"), http.statusCode))
        }
    }

    private func isDirectChild(_ hrefPath: String, of current: String) -> Bool {
        let hrefTrimmed = hrefPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let currentTrimmed = current.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if hrefTrimmed == currentTrimmed { return false }
        let prefix = currentTrimmed.isEmpty ? "" : currentTrimmed + "/"
        guard hrefTrimmed.hasPrefix(prefix) else { return currentTrimmed.isEmpty && !hrefTrimmed.contains("/") }
        let remainder = String(hrefTrimmed.dropFirst(prefix.count))
        return !remainder.isEmpty && !remainder.contains("/")
    }
}
