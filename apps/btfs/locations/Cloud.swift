// Build separately with the two reference providers. Access tokens never
// cross into the panel model. The native adapters own durable transfer state.
#if BTFS_GCS || BTFS_S3
import Foundation

struct CloudSession {
    let lease: Lease

    #if BTFS_GCS
    let client: GCS
    init(_ client: GCS, profileID: UUID) throws {
        self.client = client
        let profile = client.profile
        _ = try client.permit(.list, profile.prefix)
        let (grant, _) = try client.borrow()
        guard grant.profile == profile, grant.list, grant.checked <= Date().timeIntervalSince1970,
              grant.expires > Date().timeIntervalSince1970 else { throw LocationError.denied }
        var rights: Set<LocationRight> = [.list]
        if grant.read { rights.formUnion([.read, .versions, .details]) }
        if grant.write { rights.insert(.write) }
        lease = try Self.session(.gcs, profile, rights, profileID)
    }
    #else
    let client: S3
    init(_ client: S3, provider: Provider, profileID: UUID) throws {
        guard [.aws, .minio, .r2].contains(provider) else { throw LocationError.denied }
        self.client = client
        let grant = try client.credentials()
        guard grant.list else { throw LocationError.denied }
        var rights: Set<LocationRight> = [.list]
        if grant.read { rights.formUnion([.read, .versions, .details]) }
        if grant.write { rights.insert(.write) }
        lease = try Self.session(provider, client.profile, rights, profileID)
    }
    #endif

    private static func session(_ provider: Provider, _ profile: Profile, _ rights: Set<LocationRight>, _ profileID: UUID) throws -> Lease {
        guard let revision = UInt64(profile.revision), let url = URL(string: profile.origin),
              url.scheme == "http", url.host == "127.0.0.1", url.port != nil,
              url.user == nil, url.password == nil else { throw LocationError.denied }
        let account = Account(provider: provider, profile: profileID, revision: revision, alias: Name(profile.account))
        let location = Location(account: account, bucket: Name(profile.bucket), prefix: Name(profile.prefix))
        return Lease(location: location, session: UUID(), rights: rights,
                     expires: Date().addingTimeInterval(300), production: false)
    }

    func browse() throws -> Listing {
        try lease.check(.list)
        var listing = Listing(lease)
        var rows = [Entry]()
        try client.list { item in
            guard rows.count < 100000 else { throw LocationError.partial }
            #if BTFS_GCS
            let details = lease.rights.contains(.details)
            let id = Entry.ID(key: Name(item.name), kind: .object, version: details ? Name(item.generation) : nil)
            rows.append(Entry(id: id, bytes: try number(item.size), checksum: details ? "CRC32C " + item.crc32c : nil,
                              metadata: details ? item.metadata ?? [:] : [:]))
            #else
            guard lease.rights.contains(.read) else {
                let id = Entry.ID(key: Name(item), kind: .object, version: nil)
                rows.append(Entry(id: id, bytes: 0, sizeKnown: false))
                return
            }
            guard let stamp = try client.stamp(item) else { throw LocationError.stale }
            let id = Entry.ID(key: Name(item), kind: .object, version: stamp.version.map { Name($0) })
            rows.append(Entry(id: id, bytes: UInt64(stamp.size), stamp: stamp))
            #endif
        }
        try listing.append(LocationPage(lease: lease, cursor: nil, next: nil, truncated: false, entries: rows))
        return listing
    }

    #if BTFS_GCS
    func upload(_ key: Name, source: URL) throws -> String {
        try lease.check(.write)
        guard key.under(lease.location.prefix) else { throw LocationError.denied }
        return try client.upload(key.text, from: source)
    }
    #else
    func upload(_ key: Name, source: URL, approveReadBack: Bool, worker: Multipart) throws -> String {
        try lease.check(.write)
        guard worker.client.profile == client.profile, worker.client.directory == client.directory,
              key.under(lease.location.prefix), approveReadBack else { throw LocationError.denied }
        return try worker.run(source: source, key: key.text).result
    }
    #endif

    func download(_ row: Entry.ID, in list: Listing, to target: URL) throws {
        try lease.check(.read)
        let entry = try list.entry(row, current: lease)
        #if BTFS_GCS
        guard let version = entry.id.version else { throw LocationError.stale }
        try client.download(row.key.text, generation: version.text, to: target)
        #else
        guard let stamp = entry.stamp, try client.stamp(row.key.text) == stamp,
              stamp.size == entry.bytes else { throw LocationError.stale }
        let part = client.directory.appendingPathComponent(UUID().uuidString)
        defer { unlink(part.path) }
        try client.read(row.key.text, stamp: stamp, into: part)
        guard link(part.path, target.path) == 0 else { throw S3Error.conflict }
        #endif
    }
}
#endif
