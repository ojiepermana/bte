import Foundation

struct LocalPath: Codable, Equatable {
    let path: String
    let objects: [String]
    let slots: [String]
    let directory: Bool
    let revision: String
    let links: UInt16

    var object: String { objects.last! }

    static func fold(_ name: String) -> String {
        name.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            .decomposedStringWithCanonicalMapping
    }

    func slot(_ name: String) -> String {
        opaque("slot:\(object):\(Self.fold(name))")
    }

    static func validate(_ name: String) throws {
        guard !name.isEmpty, name != ".", name != "..", !name.utf8.contains(47),
              !name.utf8.contains(0), name.utf8.count <= 255 else { throw ReservationError.unsafe }
    }

    // The host supplies an absolute physical root. Include its ancestors so
    // different configured roots still contend on a common directory rename.
    init(root: String, relative: String) throws {
        guard root.utf8.first == 47, relative.utf8.first != 47 else { throw ReservationError.unsafe }
        let suffix = relative.isEmpty ? "" : "/" + relative
        let full = root + suffix
        var current = ""
        var ids = [String]()
        var names = [String]()
        var info = stat()
        for part in full.utf8.dropFirst().split(separator: 47, omittingEmptySubsequences: false) {
            let name = String(decoding: part, as: UTF8.self)
            try Self.validate(name)
            if let parent = ids.last {
                guard info.st_mode & S_IFMT == S_IFDIR else { throw ReservationError.unsafe }
                names.append(opaque("slot:\(parent):\(Self.fold(name))"))
            }
            current += "/" + name
            guard lstat(current, &info) == 0,
                  [S_IFDIR, S_IFREG].contains(info.st_mode & S_IFMT) else { throw ReservationError.unsafe }
            let values = try URL(fileURLWithPath: current).resourceValues(forKeys: [.volumeUUIDStringKey])
            guard let volume = values.volumeUUIDString else { throw ReservationError.unsafe }
            ids.append(opaque("object:\(volume):\(info.st_ino)"))
        }
        guard !ids.isEmpty else { throw ReservationError.unsafe }
        path = full
        objects = ids
        slots = names
        links = info.st_nlink
        directory = info.st_mode & S_IFMT == S_IFDIR
        revision = "\(info.st_size):\(info.st_mtimespec):\(info.st_ctimespec)"
    }

    func validateDestination(_ parent: LocalPath) throws {
        guard parent.directory, !parent.objects.contains(object) else { throw ReservationError.unsafe }
    }

    func protect(_ right: Right, in claim: inout Claim) {
        for key in objects.dropLast() + slots.dropLast() { claim.add(key, .read) }
        claim.add(object, right)
        if let slot = slots.last { claim.add(slot, right) }
    }
}
