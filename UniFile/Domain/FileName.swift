import Foundation

enum FileName {
    static func unique(_ desired: String, existing: Set<String>) -> String {
        if !existing.contains(desired) { return desired }
        let base = (desired as NSString).deletingPathExtension
        let ext = (desired as NSString).pathExtension
        var index = 2
        while true {
            let candidate = ext.isEmpty ? "\(base) \(index)" : "\(base) \(index).\(ext)"
            if !existing.contains(candidate) { return candidate }
            index += 1
        }
    }

    static func duplicate(of item: FileItem, existing: Set<String>) -> String {
        let proposed: String
        if item.isDirectory {
            proposed = "\(item.name) copy"
        } else {
            let base = (item.name as NSString).deletingPathExtension
            let ext = (item.name as NSString).pathExtension
            proposed = ext.isEmpty ? "\(base) copy" : "\(base) copy.\(ext)"
        }
        return unique(proposed, existing: existing)
    }
}
