#if BTE_LOCAL_QUALIFICATION && BTFS_TRANSFER
import Foundation

struct TransferTarget: Codable, Equatable {
    let operation: UUID
    let location: Location
    let key: Name
}

struct TransferFile: Codable {
    let relative: String
    let revision: LocalPath
    let digest: String
    let bytes: UInt64
    let targets: [TransferTarget]
}

struct TransferPlan: Codable {
    let root: String
    let source: Location
    let files: [TransferFile]
    let bytes, deliveryBytes: UInt64
    let mode: SourcePlan.Mode
    let duration: UInt64

    // The listing is the completed recursive inventory reviewed by the user.
    // Prefix selection expands only its reviewed leaves, never a later scan.
    init(root: String, inventory: Listing, selected: Set<Entry.ID>, destinations: [Listing],
         mode: SourcePlan.Mode = .copy, duration: UInt64 = 0,
         names: [Entry.ID: [Location: String]] = [:]) throws {
        let origin = inventory.lease.location
        try inventory.lease.check(.read)
        guard inventory.complete, origin.account.provider == .local, !selected.isEmpty,
              selected.isSubset(of: Set(inventory.rows.map(\.id))),
              !destinations.isEmpty, (mode == .retain) == (duration > 0)
            else { throw LocationError.partial }
        var targets = [Listing]()
        for target in destinations {
            let location = target.lease.location
            guard target.complete, location != origin else { throw LocationError.mapping }
            try target.lease.check(.write)
            try target.lease.check(.read)
            if let prior = targets.first(where: { $0.lease.location == location }) {
                guard prior.lease == target.lease else { throw LocationError.stale }
                continue
            }
            guard !targets.contains(where: {
                let other = $0.lease.location
                return other.account.profile == location.account.profile &&
                    (other.account != location.account ||
                     (other.bucket == location.bucket && other.prefix == location.prefix))
            }) else { throw LocationError.mapping }
            targets.append(target)
        }
        let folders = selected.filter { $0.kind == .prefix }.map(\.key)
        var rows = [TransferFile](), total: UInt64 = 0
        var sources = Set<Name>()
        var used = [UUID: [Name: Set<Name>]]()
        for row in inventory.rows where row.leaf &&
            (selected.contains(row.id) || folders.contains(where: { row.id.key.under($0) })) {
            let name = String(decoding: row.id.key.text.utf8.dropFirst(origin.prefix.text.utf8.count), as: UTF8.self)
            let local = try LocalPath(root: root, relative: name)
            let attrs = try FileManager.default.attributesOfItem(atPath: local.path)
            guard sources.insert(row.id.key).inserted, !local.directory, row.sizeKnown, attrs[.size] as? UInt64 == row.bytes,
                  let expected = row.checksum, try sourceDigest(local.path) == expected,
                  try LocalPath(root: root, relative: name) == local,
                  mode == .copy || local.links == 1 else { throw LocationError.stale }
            let bindings = try targets.map { target -> TransferTarget in
                let location = target.lease.location
                let key = try inventory.destination(row, in: target, choice: names[row.id]?[location])
                let identity = location.account.provider.cloud ? key : Name(LocalPath.fold(key.text))
                guard used[location.account.profile, default: [:]][location.bucket, default: []].insert(identity).inserted
                    else { throw LocationError.mapping }
                return TransferTarget(operation: UUID(), location: location, key: key)
            }
            guard row.bytes <= UInt64.max - total else { throw LocationError.partial }
            total += row.bytes
            rows.append(TransferFile(relative: name, revision: local, digest: expected,
                                     bytes: row.bytes, targets: bindings))
        }
        let (all, overflow) = total.multipliedReportingOverflow(by: UInt64(targets.count))
        guard !overflow, !rows.isEmpty else { throw LocationError.partial }
        self.root = root
        source = origin
        files = rows
        bytes = total
        deliveryBytes = all
        self.mode = mode
        self.duration = duration
    }
}

struct TransferProof {
    let target: TransferTarget
    let digest: String
    let bytes: UInt64
    let version: String?
}

// Worker adapters must prove the private prefix before resuming, fence
// publication by lease and generation, and never overwrite an existing key.
protocol TransferEndpoint {
    func current() throws -> Lease
    func remainingCapacity() throws -> UInt64
    func stage(_ file: TransferFile, to target: TransferTarget, lease: Lease,
               check: () throws -> Void) throws
    func publishIfAbsent(_ target: TransferTarget, lease: Lease) throws
    func inspect(_ target: TransferTarget, lease: Lease) throws -> TransferProof
}
#endif
