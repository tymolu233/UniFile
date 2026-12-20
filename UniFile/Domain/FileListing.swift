import Foundation

enum SortKey: String, Codable, CaseIterable, Sendable {
    case name, date, size, type
}

struct ListingPreferences: Codable, Equatable, Sendable {
    var showHiddenFiles: Bool = false
    var showExtensions: Bool = true
    var sortKey: SortKey = .name
    var sortAscending: Bool = true
    var foldersFirst: Bool = true
    var iconView: Bool = false
}

enum FileListing {
    static func apply(_ items: [FileItem], preferences: ListingPreferences) -> [FileItem] {
        let visible = items.filter { preferences.showHiddenFiles || !$0.isHidden }
        return visible.sorted { lhs, rhs in
            if preferences.foldersFirst, lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory && !rhs.isDirectory
            }
            let ordered: Bool
            switch preferences.sortKey {
            case .name:
                ordered = lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case .date:
                ordered = (lhs.modifiedAt ?? .distantPast) < (rhs.modifiedAt ?? .distantPast)
            case .size:
                ordered = (lhs.size ?? 0) < (rhs.size ?? 0)
            case .type:
                if lhs.fileExtension == rhs.fileExtension {
                    ordered = lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                } else {
                    ordered = lhs.fileExtension < rhs.fileExtension
                }
            }
            return preferences.sortAscending ? ordered : !ordered
        }
    }
}
