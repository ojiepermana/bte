import Foundation

enum LocationError: Error { case denied, partial, mapping, stale, cancelled, reconcile }
enum Provider: String, Codable, CaseIterable {
    case local, disk, nas, ftp, ftps, sftp, aws, minio, r2, gcs
    var cloud: Bool { [.aws, .minio, .r2, .gcs].contains(self) }
}

// Opaque provider names must survive Swift's canonical Unicode equivalence.
struct Name: Hashable, Codable, ExpressibleByStringLiteral {
    let text: String
    init(_ text: String) { self.text = text }
    init(stringLiteral value: String) { text = value }
    static func == (a: Name, b: Name) -> Bool { a.text.utf8.elementsEqual(b.text.utf8) }
    func hash(into hasher: inout Hasher) { hasher.combine(Data(text.utf8)) }
    func under(_ prefix: Name) -> Bool { text.utf8.starts(with: prefix.text.utf8) }
}

struct Account: Hashable, Codable {
    let provider: Provider
    let profile: UUID
    let revision: UInt64
    let alias: Name
}

struct Location: Hashable, Codable {
    let account: Account
    let bucket: Name
    let prefix: Name
}

struct Tabs: Codable, Equatable {
    var items: [Location]
    var index: Int
    var current: Location { items[index] }
}

struct Panels: Codable, Equatable {
    var left, right: Tabs
    var fromRight = false
    var favorites: [[Location]] = []

    mutating func swap() {
        (left, right) = (right, left)
        fromRight.toggle()
    }

    static func restore(_ data: Data, known: (Location) -> Bool) throws -> Panels {
        let saved = try JSONDecoder().decode(Self.self, from: data)
        for side in [saved.left, saved.right] {
            guard side.items.indices.contains(side.index),
                  side.items.allSatisfy(known) else { throw LocationError.stale }
        }
        guard saved.favorites.allSatisfy({ $0.count == 2 && $0.allSatisfy(known) })
            else { throw LocationError.stale }
        return saved
    }
}

enum LocationRight: Hashable { case buckets, list, details, versions, read, write, remove, abort }
struct Lease: Equatable {
    let location: Location
    let session: UUID
    let rights: Set<LocationRight>
    let expires: Date
    let production: Bool
    func check(_ right: LocationRight) throws {
        guard !production, expires > Date(), rights.contains(right) else { throw LocationError.denied }
    }
}

enum Impact: String {
    case unknown = "Dampak belum diketahui"
    case retained = "Dilindungi retensi"
    case marker = "Buat penanda hapus, versi lama tetap ada"
    case permanent = "Hapus permanen"
}

struct Entry {
    enum Kind: String { case bucket, prefix, object, file }
    struct ID: Hashable {
        let key: Name
        let kind: Kind
        let version: Name?
    }
    let id: ID
    let bytes: UInt64
    var type, modified, checksum, storage: String?
    var metadata: [String: String] = [:]
    var impact: Impact = .unknown
    var sizeKnown = true
    #if BTFS_S3
    var stamp: ObjectStamp?
    #endif
    var leaf: Bool { id.kind == .object || id.kind == .file }
}

struct LocationPage {
    let lease: Lease
    let cursor: Name?
    let next: Name?
    let truncated: Bool
    let entries: [Entry]
}

struct Listing {
    let lease: Lease
    private(set) var rows: [Entry] = []
    private(set) var complete = false
    private(set) var cursor: Name?
    private var tokens = Set<Name>()
    private var ids = Set<Entry.ID>()
    private var failed = false

    init(_ lease: Lease) { self.lease = lease }

    mutating func append(_ page: LocationPage) throws {
        defer { if failed { complete = false } }
        guard !failed, !complete else { failed = true; throw LocationError.partial }
        failed = true
        let location = lease.location
        let buckets = location.account.provider.cloud && location.bucket.text.isEmpty
        try lease.check(buckets ? .buckets : .list)
        guard page.lease == lease, page.cursor == cursor, page.truncated == (page.next != nil),
              tokens.count < 10000, rows.count + page.entries.count <= 100000 else { throw LocationError.partial }
        if let next = page.next {
            guard !next.text.isEmpty, tokens.insert(next).inserted else { throw LocationError.partial }
        }
        var accepted = [Entry]()
        var previous = rows.last?.id.key
        for var row in page.entries {
            let id = row.id
            if let previous, id.key.text.utf8.lexicographicallyPrecedes(previous.text.utf8) {
                throw LocationError.partial
            }
            previous = id.key
            guard !id.key.text.isEmpty, buckets == (id.kind == .bucket),
                  id.key.under(location.prefix), ids.insert(id).inserted,
                  id.kind != .prefix || (id.key.text.hasSuffix("/") && id.key != location.prefix),
                  id.kind != .bucket || !id.key.text.contains("/"),
                  !location.account.provider.cloud || id.kind != .file,
                  id.version == nil || lease.rights.contains(.versions) else { throw LocationError.partial }
            if !lease.rights.contains(.details) {
                row = Entry(id: id, bytes: row.bytes, sizeKnown: row.sizeKnown)
            }
            accepted.append(row)
        }
        rows += accepted
        cursor = page.next
        complete = cursor == nil
        failed = false
    }

    func entry(_ id: Entry.ID, current: Lease) throws -> Entry {
        guard complete, lease == current, let row = rows.first(where: { $0.id == id }), row.leaf
            else { throw LocationError.stale }
        try lease.check(.list)
        return row
    }

    // One contract for preview and execution. Explicit cloud choices are
    // complete opaque keys. Only local choices represent a path component.
    func destination(_ row: Entry, in target: Listing, choice: String?) throws -> Name {
        guard complete, target.complete, row.leaf else { throw LocationError.partial }
        let location = target.lease.location
        if location.account.provider.cloud {
            let relative = row.id.key.text.utf8.dropFirst(lease.location.prefix.text.utf8.count)
            let key = Name(choice ?? (location.prefix.text + String(decoding: relative, as: UTF8.self)))
            guard !location.bucket.text.isEmpty, key.under(location.prefix), key != location.prefix,
                  !key.text.utf8.contains(0), !target.rows.contains(where: { $0.id.key == key })
                else { throw LocationError.mapping }
            return key
        }
        let occupied = target.rows.map {
            String(decoding: $0.id.key.text.utf8.dropFirst(location.prefix.text.utf8.count), as: UTF8.self)
        }
        let relative = try mapping(row, occupied: occupied, choice: choice)
        return Name(location.prefix.text + relative)
    }

    func mapping(_ row: Entry, occupied: [String], choice: String? = nil) throws -> String {
        let key = row.id.key.text.utf8.dropFirst(lease.location.prefix.text.utf8.count)
        let name = choice ?? String(decoding: key, as: UTF8.self)
        let parts = name.components(separatedBy: "/")
        guard parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." &&
            $0.utf8.count <= 255 && $0.rangeOfCharacter(from: .controlCharacters) == nil }),
            choice == nil || parts.count == 1 else { throw LocationError.mapping }
        func folded(_ value: String) -> String {
            value.precomposedStringWithCanonicalMapping.folding(options: .caseInsensitive,
                                                               locale: Locale(identifier: "en_US_POSIX"))
        }
        let target = folded(name)
        func conflicts(_ other: String, directory: Bool) -> Bool {
            let value = folded(other)
            return value == target || value.hasPrefix(target + "/") || (!directory && target.hasPrefix(value + "/"))
        }
        guard !occupied.contains(where: { conflicts($0, directory: false) }) else { throw LocationError.mapping }
        for item in rows where item.id != row.id {
            var other = String(decoding: item.id.key.text.utf8.dropFirst(lease.location.prefix.text.utf8.count), as: UTF8.self)
            if !item.leaf && other.hasSuffix("/") { other.removeLast() }
            if conflicts(other, directory: !item.leaf) { throw LocationError.mapping }
        }
        return name
    }
}
