import Foundation
import SQLite3

struct PlaybackRecord: Identifiable, Hashable, Sendable {
    var id: String
    var locationId: UUID
    var virtualPath: String
    var itemId: String
    var title: String
    var positionSec: Double
    var durationSec: Double
    var updatedAt: Date

    var progress: Double {
        guard durationSec > 0 else { return 0 }
        return positionSec / durationSec
    }

    var isContinueWatching: Bool {
        progress > 0.05 && progress < 0.95
    }
}

final class PlaybackHistoryStore: @unchecked Sendable {
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "unifile.history")

    init(fileURL: URL) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if sqlite3_open(fileURL.path, &db) != SQLITE_OK {
            throw UniFileError.operationFailed(L10n.t("error.historyOpen"))
        }
        try exec("""
        CREATE TABLE IF NOT EXISTS playback_history (
          id TEXT PRIMARY KEY,
          location_id TEXT NOT NULL,
          virtual_path TEXT NOT NULL,
          item_id TEXT NOT NULL,
          title TEXT,
          position_sec REAL,
          duration_sec REAL,
          updated_at REAL
        );
        """)
        try exec("CREATE INDEX IF NOT EXISTS idx_history_updated ON playback_history(updated_at DESC);")
    }

    deinit {
        sqlite3_close(db)
    }

    func upsert(_ record: PlaybackRecord) throws {
        try queue.sync {
            let sql = """
            INSERT INTO playback_history (id, location_id, virtual_path, item_id, title, position_sec, duration_sec, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
              title=excluded.title,
              position_sec=excluded.position_sec,
              duration_sec=excluded.duration_sec,
              updated_at=excluded.updated_at;
            """
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
                throw UniFileError.operationFailed(L10n.t("error.historyWrite"))
            }
            defer { sqlite3_finalize(statement) }
            sqlite3_bind_text(statement, 1, record.id, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, record.locationId.uuidString, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 3, record.virtualPath, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 4, record.itemId, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 5, record.title, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(statement, 6, record.positionSec)
            sqlite3_bind_double(statement, 7, record.durationSec)
            sqlite3_bind_double(statement, 8, record.updatedAt.timeIntervalSince1970)
            guard sqlite3_step(statement) == SQLITE_DONE else {
                throw UniFileError.operationFailed(L10n.t("error.historySave"))
            }
        }
    }

    func record(id: String) throws -> PlaybackRecord? {
        try all().first { $0.id == id }
    }

    func all() throws -> [PlaybackRecord] {
        try queue.sync {
            let sql = "SELECT id, location_id, virtual_path, item_id, title, position_sec, duration_sec, updated_at FROM playback_history ORDER BY updated_at DESC;"
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
                throw UniFileError.operationFailed(L10n.t("error.historyRead"))
            }
            defer { sqlite3_finalize(statement) }
            var rows: [PlaybackRecord] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                rows.append(
                    PlaybackRecord(
                        id: string(statement, 0),
                        locationId: UUID(uuidString: string(statement, 1)) ?? UUID(),
                        virtualPath: string(statement, 2),
                        itemId: string(statement, 3),
                        title: string(statement, 4),
                        positionSec: sqlite3_column_double(statement, 5),
                        durationSec: sqlite3_column_double(statement, 6),
                        updatedAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 7))
                    )
                )
            }
            return rows
        }
    }

    func continueWatching() throws -> [PlaybackRecord] {
        try all().filter(\.isContinueWatching)
    }

    func delete(id: String) throws {
        try queue.sync {
            let sql = "DELETE FROM playback_history WHERE id = ?;"
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
                throw UniFileError.operationFailed(L10n.t("error.historyWrite"))
            }
            defer { sqlite3_finalize(statement) }
            sqlite3_bind_text(statement, 1, id, -1, SQLITE_TRANSIENT)
            guard sqlite3_step(statement) == SQLITE_DONE else {
                throw UniFileError.operationFailed(L10n.t("error.historySave"))
            }
        }
    }

    func clear() throws {
        try queue.sync {
            try exec("DELETE FROM playback_history;")
        }
    }

    static func makeID(locationId: UUID, path: VirtualPath, item: FileItem) -> String {
        "\(locationId.uuidString)|\(path.appending(item.name).posixPath)"
    }

    private func exec(_ sql: String) throws {
        var error: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &error) != SQLITE_OK {
            let message = error.map { String(cString: $0) } ?? "sqlite error"
            sqlite3_free(error)
            throw UniFileError.operationFailed(message)
        }
    }

    private func string(_ statement: OpaquePointer?, _ index: Int32) -> String {
        guard let cString = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: cString)
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
