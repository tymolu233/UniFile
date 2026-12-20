import XCTest
@testable import UniFile

final class StubURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            guard let handler = Self.handler else { throw URLError(.badServerResponse) }
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class WebDAVVolumeTests: XCTestCase {
    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    func testListParsesPropfindAndSkipsCurrentDirectory() async throws {
        let xml = """
        <?xml version="1.0"?>
        <d:multistatus xmlns:d="DAV:">
          <d:response>
            <d:href>/dav/</d:href>
            <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop></d:propstat>
          </d:response>
          <d:response>
            <d:href>/dav/Movies/</d:href>
            <d:propstat><d:prop>
              <d:displayname>Movies</d:displayname>
              <d:resourcetype><d:collection/></d:resourcetype>
            </d:prop></d:propstat>
          </d:response>
          <d:response>
            <d:href>/dav/readme.txt</d:href>
            <d:propstat><d:prop>
              <d:displayname>readme.txt</d:displayname>
              <d:getcontentlength>12</d:getcontentlength>
              <d:resourcetype/>
            </d:prop></d:propstat>
          </d:response>
        </d:multistatus>
        """
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.httpMethod, "PROPFIND")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Depth"), "1")
            let response = HTTPURLResponse(url: request.url!, statusCode: 207, httpVersion: nil, headerFields: nil)!
            return (response, Data(xml.utf8))
        }

        let volume = makeVolume()
        let items = try await volume.list(path: VirtualPath(locationId: volume.locationId))
        XCTAssertEqual(Set(items.map(\.name)), Set(["Movies", "readme.txt"]))
        XCTAssertEqual(items.first { $0.name == "Movies" }?.kind, .directory)
        XCTAssertEqual(items.first { $0.name == "readme.txt" }?.size, 12)
    }

    func testListParsesThousandRemoteEntries() async throws {
        var xml = """
        <?xml version="1.0"?>
        <d:multistatus xmlns:d="DAV:">
          <d:response>
            <d:href>/dav/</d:href>
            <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop></d:propstat>
          </d:response>
        """
        for index in 0..<1000 {
            xml += """
              <d:response>
                <d:href>/dav/file-\(index).txt</d:href>
                <d:propstat><d:prop>
                  <d:getcontentlength>1</d:getcontentlength>
                  <d:resourcetype/>
                </d:prop></d:propstat>
              </d:response>
            """
        }
        xml += "</d:multistatus>"
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 207, httpVersion: nil, headerFields: nil)!
            return (response, Data(xml.utf8))
        }
        let volume = makeVolume()
        let items = try await volume.list(path: VirtualPath(locationId: volume.locationId))
        XCTAssertEqual(items.count, 1000)
    }

    func testListKeepsOnlyDirectChildren() async throws {
        let xml = """
        <?xml version="1.0"?>
        <d:multistatus xmlns:d="DAV:">
          <d:response>
            <d:href>/dav/</d:href>
            <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop></d:propstat>
          </d:response>
          <d:response>
            <d:href>/dav/Movies/</d:href>
            <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop></d:propstat>
          </d:response>
          <d:response>
            <d:href>/dav/Movies/clip.mkv</d:href>
            <d:propstat><d:prop>
              <d:getcontentlength>99</d:getcontentlength>
              <d:resourcetype/>
            </d:prop></d:propstat>
          </d:response>
        </d:multistatus>
        """
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 207, httpVersion: nil, headerFields: nil)!
            return (response, Data(xml.utf8))
        }
        let volume = makeVolume()
        let items = try await volume.list(path: VirtualPath(locationId: volume.locationId))
        XCTAssertEqual(items.map(\.name), ["Movies"])
    }

    func testListUsesHrefNameWhenDisplayNameDiffers() async throws {
        let xml = """
        <?xml version="1.0"?>
        <d:multistatus xmlns:d="DAV:">
          <d:response>
            <d:href>/dav/</d:href>
            <d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop></d:propstat>
          </d:response>
          <d:response>
            <d:href>/dav/clip.mkv</d:href>
            <d:propstat><d:prop>
              <d:displayname>Holiday Clip</d:displayname>
              <d:getcontentlength>99</d:getcontentlength>
              <d:resourcetype/>
            </d:prop></d:propstat>
          </d:response>
        </d:multistatus>
        """
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 207, httpVersion: nil, headerFields: nil)!
            return (response, Data(xml.utf8))
        }
        let volume = makeVolume()
        let items = try await volume.list(path: VirtualPath(locationId: volume.locationId))
        XCTAssertEqual(items.map(\.name), ["clip.mkv"])
        XCTAssertEqual(items.first?.size, 99)
    }

    func testCreateRenameAndDeleteUseWebDAVMethods() async throws {
        var methods: [String] = []
        StubURLProtocol.handler = { request in
            methods.append(request.httpMethod ?? "")
            let code: Int
            switch request.httpMethod {
            case "MKCOL": code = 201
            case "MOVE": code = 201
            case "DELETE": code = 204
            default: code = 200
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        let volume = makeVolume()
        let path = VirtualPath(locationId: volume.locationId)
        try await volume.createDirectory(path: path, name: "Inbox")
        try await volume.rename(path: path, item: FileItem(id: "Inbox", name: "Inbox", kind: .directory), to: "Archive")
        try await volume.delete(path: path, items: [FileItem(id: "Archive", name: "Archive", kind: .directory)])
        XCTAssertEqual(methods, ["MKCOL", "MOVE", "DELETE"])
    }

    func testUploadDownloadAndCopyUseFileTransfers() async throws {
        var methods: [String] = []
        StubURLProtocol.handler = { request in
            methods.append(request.httpMethod ?? "")
            if request.httpMethod == "GET" {
                let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (response, Data("payload".utf8))
            }
            let code = request.httpMethod == "COPY" ? 201 : 201
            let response = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        let volume = makeVolume()
        let path = VirtualPath(locationId: volume.locationId)
        let source = FileManager.default.temporaryDirectory.appendingPathComponent("upload-\(UUID().uuidString).txt")
        try "payload".write(to: source, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: source) }
        try await volume.upload(path: path, localURL: source)

        let downloaded = FileManager.default.temporaryDirectory.appendingPathComponent("download-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: downloaded) }
        try await volume.download(path: path, item: FileItem(id: source.lastPathComponent, name: source.lastPathComponent, kind: .file), to: downloaded)
        XCTAssertEqual(try String(contentsOf: downloaded, encoding: .utf8), "payload")

        try await volume.copy(from: path, to: path.appending("Backup"), items: [FileItem(id: "clip.mkv", name: "clip.mkv", kind: .file)])
        XCTAssertEqual(methods, ["PUT", "GET", "COPY"])
    }

    func testRangeReadSendsRangeHeader() async throws {
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Range"), "bytes=2-4")
            let response = HTTPURLResponse(url: request.url!, statusCode: 206, httpVersion: nil, headerFields: nil)!
            return (response, Data("cde".utf8))
        }
        let volume = makeVolume()
        let item = FileItem(id: "letters.txt", name: "letters.txt", kind: .file)
        let data = try await volume.read(
            path: VirtualPath(locationId: volume.locationId),
            item: item,
            range: ByteRange(start: 2, endInclusive: 4)
        )
        XCTAssertEqual(String(data: data, encoding: .utf8), "cde")
    }

    private func makeVolume() -> WebDAVVolume {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: config)
        let connection = Connection(
            id: UUID(),
            displayName: "NAS",
            kind: .webdav,
            credentialRef: "conn.test",
            metadata: .webdav(WebDAVMetadata(host: "nas.local", port: 5005, useTLS: false, path: "/dav", username: "user", allowInsecureTLS: false))
        )
        guard case .webdav(let metadata) = connection.metadata else {
            fatalError("expected webdav")
        }
        return WebDAVVolume(connection: connection, metadata: metadata, password: "secret", session: session)
    }
}
