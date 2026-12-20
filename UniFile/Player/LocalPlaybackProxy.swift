import Foundation
import Network

final class LocalPlaybackProxy: @unchecked Sendable {
    struct Source {
        var volume: VolumeProtocol
        var directory: VirtualPath
        var item: FileItem
        var size: Int64
    }

    private var listener: NWListener?
    private var sources: [String: Source] = [:]
    private let lock = NSLock()
    private(set) var port: UInt16 = 0

    func start() async throws {
        if listener != nil, port != 0 { return }
        let listener = try NWListener(using: .tcp, on: .any)
        listener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }
        listener.stateUpdateHandler = { [weak self] state in
            if case .ready = state, let port = listener.port {
                self?.port = port.rawValue
            }
        }
        listener.start(queue: .global(qos: .userInitiated))
        self.listener = listener
        try await waitForPort()
    }

    func stop() {
        listener?.cancel()
        listener = nil
        port = 0
        lock.lock()
        sources.removeAll()
        lock.unlock()
    }

    func register(volume: VolumeProtocol, directory: VirtualPath, item: FileItem, size: Int64) async throws -> URL {
        try await start()
        let token = UUID().uuidString
        lock.lock()
        sources[token] = Source(volume: volume, directory: directory, item: item, size: size)
        lock.unlock()
        guard port != 0, let url = URL(string: "http://127.0.0.1:\(port)/play/\(token)/\(item.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? item.name)") else {
            throw UniFileError.operationFailed("无法创建本地播放地址")
        }
        return url
    }

    private func waitForPort() async throws {
        let deadline = Date().addingTimeInterval(2)
        while port == 0 && Date() < deadline {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        if port == 0 {
            throw UniFileError.operationFailed("本地播放服务未能启动")
        }
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: .global(qos: .userInitiated))
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, _, _ in
            guard let self, let data, let request = String(data: data, encoding: .utf8) else {
                connection.cancel()
                return
            }
            Task {
                let response = await self.respond(to: request)
                connection.send(content: response, completion: .contentProcessed { _ in
                    connection.cancel()
                })
            }
        }
    }

    private func respond(to request: String) async -> Data {
        let lines = request.split(separator: "\r\n", omittingEmptySubsequences: false).map(String.init)
        guard let requestLine = lines.first else { return httpError(400) }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return httpError(400) }
        let method = String(parts[0])
        let path = String(parts[1])
        let token = path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
        lock.lock()
        let source = sources[token]
        lock.unlock()
        guard let source else { return httpError(404) }

        var rangeHeader: String?
        for line in lines {
            if line.lowercased().hasPrefix("range:") {
                rangeHeader = line.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces)
            }
        }

        do {
            if method == "HEAD" {
                return headers(status: "200 OK", length: source.size, range: nil, total: source.size, contentType: mime(for: source.item))
            }
            let range = parseRange(rangeHeader, size: source.size)
            let data = try await source.volume.read(path: source.directory, item: source.item, range: range)
            if let range {
                let end = range.endInclusive ?? (source.size - 1)
                var response = headers(
                    status: "206 Partial Content",
                    length: Int64(data.count),
                    range: (range.start, end),
                    total: source.size,
                    contentType: mime(for: source.item)
                )
                response.append(data)
                return response
            } else {
                var response = headers(status: "200 OK", length: Int64(data.count), range: nil, total: source.size, contentType: mime(for: source.item))
                response.append(data)
                return response
            }
        } catch {
            return httpError(500)
        }
    }

    private func parseRange(_ header: String?, size: Int64) -> ByteRange? {
        guard let header, header.hasPrefix("bytes=") else { return nil }
        let spec = header.dropFirst(6)
        let parts = spec.split(separator: "-", omittingEmptySubsequences: false)
        let start = Int64(parts.first ?? "0") ?? 0
        let end: Int64?
        if parts.count > 1, let value = Int64(parts[1]) {
            end = value
        } else {
            end = size > 0 ? size - 1 : nil
        }
        return ByteRange(start: start, endInclusive: end)
    }

    private func headers(status: String, length: Int64, range: (Int64, Int64)?, total: Int64, contentType: String) -> Data {
        var text = "HTTP/1.1 \(status)\r\n"
        text += "Content-Type: \(contentType)\r\n"
        text += "Accept-Ranges: bytes\r\n"
        text += "Content-Length: \(length)\r\n"
        if let range {
            text += "Content-Range: bytes \(range.0)-\(range.1)/\(total)\r\n"
        }
        text += "Connection: close\r\n\r\n"
        return Data(text.utf8)
    }

    private func httpError(_ code: Int) -> Data {
        Data("HTTP/1.1 \(code) Error\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
    }

    private func mime(for item: FileItem) -> String {
        switch item.fileExtension {
        case "mp4", "m4v": return "video/mp4"
        case "mov": return "video/quicktime"
        case "mp3": return "audio/mpeg"
        default: return "application/octet-stream"
        }
    }
}
