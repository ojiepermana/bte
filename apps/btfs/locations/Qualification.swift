#if BTFS_QUALIFICATION
import Foundation
import CryptoKit

// Disposable namespace. Keys are never interpreted as paths. Each entry
// owns a separate immutable blob in a private directory on the test volume.
final class QualificationStore: LocationAdapter {
    struct Blob {
        let entry: Entry
        let url: URL
    }
    let root: URL
    let location: Location
    var rights: Set<LocationRight> = [.list, .read, .write, .versions, .details, .remove, .abort, .buckets]
    var session = UUID()
    let expires = Date().addingTimeInterval(3600)
    var online = true
    var loseReply = false
    var entries = [Entry.ID: Blob]()
    var uploads = Set<UploadID>()
    private var input: (Entry.ID, FileHandle)?

    init(_ location: Location, parent: URL) throws {
        self.location = location
        root = parent.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
    }

    func current() throws -> Lease {
        guard online else { throw LocationError.stale }
        return Lease(location: location, session: session, rights: rights, expires: expires, production: false)
    }

    func page(after cursor: Name?) throws -> LocationPage {
        let lease = try current()
        let ordered = entries.values.map(\.entry).sorted {
            if $0.id.key != $1.id.key { return $0.id.key.text.utf8.lexicographicallyPrecedes($1.id.key.text.utf8) }
            return ($0.id.version?.text ?? "").utf8.lexicographicallyPrecedes(($1.id.version?.text ?? "").utf8)
        }
        let offset = cursor.flatMap { Int($0.text) } ?? 0
        let end = min(ordered.count, offset + 50)
        let more = end < ordered.count
        return LocationPage(lease: lease, cursor: cursor, next: more ? Name(String(end)) : nil,
                    truncated: more, entries: Array(ordered[offset..<end]))
    }

    func stat(_ id: Entry.ID) throws -> Entry {
        guard let item = entries[id] else { throw LocationError.stale }
        return item.entry
    }

    func read(_ id: Entry.ID, offset: UInt64, count: Int) throws -> Data {
        guard let blob = entries[id] else { throw LocationError.stale }
        if offset == 0 || input?.0 != id { input = (id, try FileHandle(forReadingFrom: blob.url)) }
        guard let handle = input?.1 else { throw LocationError.stale }
        try handle.seek(toOffset: offset)
        return try handle.read(upToCount: count) ?? Data()
    }

    func stage(_ key: Name, lease: Lease) throws -> PrivatePart {
        try lease.check(.write)
        guard try lease == current(), key.under(location.prefix) else { throw LocationError.stale }
        return try Part(owner: self, key: key, lease: lease)
    }

    func remove(_ id: Entry.ID, lease: Lease, impact: Impact) throws {
        try lease.check(.remove)
        guard try lease == current(), try stat(id).impact == impact, impact == .permanent,
              let blob = entries[id] else { throw LocationError.denied }
        try FileManager.default.removeItem(at: blob.url)
        entries.removeValue(forKey: id)
        if loseReply { throw LocationError.reconcile }
    }

    func abort(_ upload: UploadID, lease: Lease) throws {
        try lease.check(.abort)
        guard try lease == current(), upload.location == location, uploads.remove(upload) != nil
            else { throw LocationError.denied }
        if loseReply { throw LocationError.reconcile }
    }

    #if BTFS_TRANSFER && BTE_LOCAL_QUALIFICATION
    func transferPart(_ target: TransferTarget, lease: Lease) throws -> PrivatePart {
        guard target.location == location, let part = try stage(target.key, lease: lease) as? Part
            else { throw LocationError.stale }
        part.operation = target.operation
        return part
    }
    #endif

    private final class Part: PrivatePart {
        var operation: UUID?
        let owner: QualificationStore
        let lease: Lease
        let key: Name
        let url: URL
        let handle: FileHandle
        var proof: Data?

        init(owner: QualificationStore, key: Name, lease: Lease) throws {
            self.owner = owner
            self.lease = lease
            self.key = key
            url = owner.root.appendingPathComponent(UUID().uuidString)
            let fd = Darwin.open(url.path, O_RDWR | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
            guard fd >= 0 else { throw LocationError.denied }
            handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        }

        func append(_ data: Data) throws {
            guard try owner.current() == lease else { throw LocationError.stale }
            proof = nil
            try handle.write(contentsOf: data)
        }

        func digest() throws -> Data {
            try handle.synchronize()
            try handle.seek(toOffset: 0)
            var hash = SHA256()
            while let data = try handle.read(upToCount: 1024 * 1024), !data.isEmpty { hash.update(data: data) }
            let value = Data(hash.finalize())
            proof = value
            return value
        }

        func publishIfAbsent() throws {
            try lease.check(.write)
            guard try owner.current() == lease, let proof,
                  !owner.entries.keys.contains(where: { $0.key == key }) else { throw LocationError.stale }
            let id = Entry.ID(key: key, kind: owner.location.account.provider.cloud ? .object : .file,
                              version: Name(UUID().uuidString))
            var row = Entry(id: id, bytes: try handle.offset(), checksum: "SHA256 " + proof.base64EncodedString(),
                            impact: .permanent)
            if let operation { row.metadata["operation"] = operation.uuidString }
            try handle.close()
            owner.entries[id] = Blob(entry: row, url: url)
            if owner.loseReply { throw LocationError.reconcile }
        }

        func discard() {
            try? handle.close()
            try? FileManager.default.removeItem(at: url)
        }
    }
}
#endif
