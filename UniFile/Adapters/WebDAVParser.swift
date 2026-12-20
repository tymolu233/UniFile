import Foundation

struct WebDAVEntry: Equatable {
    var href: String
    var name: String
    var isDirectory: Bool
    var size: Int64?
    var modifiedAt: Date?
    var createdAt: Date?
}

final class WebDAVParser: NSObject, XMLParserDelegate {
    private var entries: [WebDAVEntry] = []
    private var currentHref = ""
    private var currentName = ""
    private var currentIsDirectory = false
    private var currentSize: Int64?
    private var currentModified: Date?
    private var currentCreated: Date?
    private var text = ""
    private var insideResponse = false

    func parse(_ data: Data) throws -> [WebDAVEntry] {
        entries = []
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.shouldProcessNamespaces = true
        guard parser.parse() else {
            throw UniFileError.operationFailed("无法解析 WebDAV 目录")
        }
        return entries
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        text = ""
        let name = localName(elementName, qName)
        if name == "response" {
            insideResponse = true
            currentHref = ""
            currentName = ""
            currentIsDirectory = false
            currentSize = nil
            currentModified = nil
            currentCreated = nil
        } else if name == "collection" {
            currentIsDirectory = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let name = localName(elementName, qName)
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "href":
            currentHref = value.removingPercentEncoding ?? value
        case "displayname":
            currentName = value
        case "getcontentlength":
            currentSize = Int64(value)
        case "getlastmodified":
            currentModified = Self.httpDate.date(from: value)
        case "creationdate":
            currentCreated = ISO8601DateFormatter().date(from: value)
        case "response":
            insideResponse = false
            let hrefName = URL(string: currentHref)?.lastPathComponent ?? (currentHref as NSString).lastPathComponent
            let display = currentName.isEmpty ? hrefName : currentName
            if !display.isEmpty {
                entries.append(
                    WebDAVEntry(
                        href: currentHref,
                        name: display.trimmingCharacters(in: CharacterSet(charactersIn: "/")),
                        isDirectory: currentIsDirectory,
                        size: currentSize,
                        modifiedAt: currentModified,
                        createdAt: currentCreated
                    )
                )
            }
        default:
            break
        }
        text = ""
    }

    private func localName(_ elementName: String, _ qName: String?) -> String {
        if !elementName.isEmpty { return elementName.lowercased() }
        return (qName ?? "").split(separator: ":").last.map { String($0).lowercased() } ?? ""
    }

    private static let httpDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()
}
