import Foundation
import ZIPFoundation

enum ArchiveService {
    static func unzip(archiveURL: URL, to destination: URL) throws {
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        try FileManager.default.unzipItem(at: archiveURL, to: destination)
    }

    static func zip(items: [URL], to archiveURL: URL) throws {
        if FileManager.default.fileExists(atPath: archiveURL.path) {
            try FileManager.default.removeItem(at: archiveURL)
        }
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        for item in items {
            try FileManager.default.copyItem(at: item, to: staging.appendingPathComponent(item.lastPathComponent))
        }
        try FileManager.default.zipItem(at: staging, to: archiveURL, shouldKeepParent: false)
    }
}
