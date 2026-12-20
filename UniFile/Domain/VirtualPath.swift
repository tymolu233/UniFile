import Foundation

struct VirtualPath: Codable, Hashable, Sendable {
    let locationId: UUID
    let components: [String]

    init(locationId: UUID, components: [String] = []) {
        self.locationId = locationId
        self.components = components.filter { !$0.isEmpty && $0 != "." && $0 != ".." }
    }

    var isRoot: Bool { components.isEmpty }

    var name: String { components.last ?? "" }

    var parent: VirtualPath {
        guard !components.isEmpty else { return self }
        return VirtualPath(locationId: locationId, components: Array(components.dropLast()))
    }

    func appending(_ name: String) -> VirtualPath {
        VirtualPath(locationId: locationId, components: components + [name])
    }

    var posixPath: String {
        "/" + components.joined(separator: "/")
    }

    static func parse(locationId: UUID, posixPath: String) -> VirtualPath {
        let parts = posixPath.split(separator: "/").map(String.init)
        return VirtualPath(locationId: locationId, components: parts)
    }
}
