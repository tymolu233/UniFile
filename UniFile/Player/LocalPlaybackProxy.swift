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
    private let chunkSize: Int64 = 256 * 1024

    func start() async throws {
        if listener != nil, port != 0 { return }
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        let listener = try NWListener(using: parameters, on: .any)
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
        clearSources()
    }

    func register(volume: VolumeProtocol, directory: VirtualPath, item: FileItem, size: Int64) async throws -> URL {
        try await start()
        let token = UUID().uuidString
        store(token: token, source: Source(volume: volume, directory: directory, item: item, size: size))
        guard port != 0, let url = URL(string: "http://127.0.0.1:\(port)/play/\(token)/\(item.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? item.name)") else {
            throw UniFileError.operationFailed(L10n.t("error.proxyURL"))
        }
        return url
    }

    private func waitForPort() async throws {
        let deadline = Date().addingTimeInterval(2)
        while port == 0 && Date() < deadline {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        if port == 0 {
            throw UniFileError.operationFailed(L10n.t("error.proxyStart"))
        }
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: .global(qos: .userInitiated))
        receiveRequest(connection, buffer: Data())
    }

    private func receiveRequest(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, _ in
            guard let self else {
                connection.cancel()
                return
            }
            var next = buffer
            if let data {
                next.append(data)
            }
            if let request = String(data: next, encoding: .utf8), request.contains("\r\n\r\n") {
                Task {
                    await self.serve(connection, request: request)
                }
                return
            }
            if isComplete || next.count >= 64 * 1024 {
                connection.cancel()
                return
            }
            self.receiveRequest(connection, buffer: next)
        }
    }

    private func serve(_ connection: NWConnection, request: String) async {
        let lines = request.split(separator: "\r\n", omittingEmptySubsequences: false).map(String.init)
        guard let requestLine = lines.first else {
            await send(connection, data: httpError(400), close: true)
            return
        }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else {
            await send(connection, data: httpError(400), close: true)
            return
        }
        let method = String(parts[0])
        let path = String(parts[1])
        let token = path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
        guard var source = source(for: token) else {
            await send(connection, data: httpError(404), close: true)
            return
        }

        if source.size <= 0 {
            if let fetched = try? await source.volume.metadata(path: source.directory, item: source.item).size {
                source.size = fetched
                store(token: token, source: source)
            }
        }

        var rangeHeader: String?
        for line in lines {
            if line.lowercased().hasPrefix("range:") {
                rangeHeader = line.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces)
            }
        }

        do {
            if method == "HEAD" {
                await send(
                    connection,
                    data: headers(status: "200 OK", length: max(source.size, 0), range: nil, total: max(source.size, 0), contentType: mime(for: source.item)),
                    close: true
                )
                return
            }

            let range = parseRange(rangeHeader, size: source.size)
            let start = range?.start ?? 0
            let end: Int64
            if let requestedEnd = range?.endInclusive {
                end = source.size > 0 ? min(requestedEnd, source.size - 1) : requestedEnd
            } else if source.size > 0 {
                end = source.size - 1
            } else {
                end = -1
            }

            if source.size > 0, start >= source.size {
                await send(connection, data: httpError(416), close: true)
                return
            }

            let length = end >= start ? (end - start + 1) : 0
            let header: Data
            if range != nil {
                header = headers(
                    status: "206 Partial Content",
                    length: length,
                    range: (start, max(end, start)),
                    total: max(source.size, length),
                    contentType: mime(for: source.item)
                )
            } else {
                header = headers(status: "200 OK", length: length, range: nil, total: max(source.size, length), contentType: mime(for: source.item))
            }
            await send(connection, data: header, close: false)

            var offset = start
            while offset <= end {
                let chunkEnd = min(offset + chunkSize - 1, end)
                let data = try await source.volume.read(
                    path: source.directory,
                    item: source.item,
                    range: ByteRange(start: offset, endInclusive: chunkEnd)
                )
                if data.isEmpty { break }
                await send(connection, data: data, close: false)
                offset += Int64(data.count)
            }
            connection.cancel()
        } catch {
            await send(connection, data: httpError(500), close: true)
        }
    }

    private func clearSources() {
        lock.lock()
        sources.removeAll()
        lock.unlock()
    }

    private func store(token: String, source: Source) {
        lock.lock()
        sources[token] = source
        lock.unlock()
    }

    private func source(for token: String) -> Source? {
        lock.lock()
        defer { lock.unlock() }
        return sources[token]
    }

    private func send(_ connection: NWConnection, data: Data, close: Bool) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            connection.send(content: data, completion: .contentProcessed { _ in
                if close {
                    connection.cancel()
                }
                continuation.resume()
            })
        }
    }

    private func parseRange(_ header: String?, size: Int64) -> ByteRange? {
        guard let header, header.hasPrefix("bytes=") else { return nil }
        let spec = header.dropFirst(6)
        let parts = spec.split(separator: "-", omittingEmptySubsequences: false)
        if parts.count > 1, parts[0].isEmpty, let suffix = Int64(parts[1]), size > 0 {
            let start = max(size - suffix, 0)
            return ByteRange(start: start, endInclusive: size - 1)
        }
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
