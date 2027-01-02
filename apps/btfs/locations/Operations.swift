import Foundation
import CryptoKit

// The worker supplies the lease and checks conditions atomically at publication.
// A stage is private and never doubles as the final object.
protocol LocationAdapter: AnyObject {
    func current() throws -> Lease
    func page(after: Name?) throws -> LocationPage
    func stat(_ id: Entry.ID) throws -> Entry
    func read(_ id: Entry.ID, offset: UInt64, count: Int) throws -> Data
    func stage(_ key: Name, lease: Lease) throws -> PrivatePart
    func remove(_ id: Entry.ID, lease: Lease, impact: Impact) throws
    func abort(_ upload: UploadID, lease: Lease) throws
}

protocol PrivatePart: AnyObject {
    func append(_ data: Data) throws
    func digest() throws -> Data
    func publishIfAbsent() throws
    func discard()
}

struct UploadID: Hashable {
    let location: Location
    let key, upload: Name
}

final class Locations {
    // Only the worker calls started after creating a new upload. A remote
    // listing or a restored tab cannot confer ownership.
    private(set) var pending = Set<UploadID>()
    private var finalizing = Set<UploadID>()
    private(set) var uncertain = Set<Location>()

    func started(_ id: UploadID) { pending.insert(id) }
    func completing(_ id: UploadID) { finalizing.insert(id) }
    func resolved(_ id: UploadID) { pending.remove(id); finalizing.remove(id) }

    func clean(_ id: UploadID, on adapter: LocationAdapter) throws {
        let lease = try adapter.current()
        try lease.check(.abort)
        guard lease.location == id.location, pending.contains(id), !finalizing.contains(id),
              !uncertain.contains(id.location)
            else { throw LocationError.denied }
        do { try adapter.abort(id, lease: lease) }
        catch {
            finalizing.insert(id)
            uncertain.insert(id.location)
            throw LocationError.reconcile
        }
        resolved(id)
    }

    func browse(_ adapter: LocationAdapter, cancelled: () -> Bool = { false }) throws -> Listing {
        let lease = try adapter.current()
        let location = lease.location
        try lease.check(location.account.provider.cloud && location.bucket.text.isEmpty ? .buckets : .list)
        var list = Listing(lease)
        repeat {
            guard !cancelled() else { throw LocationError.cancelled }
            let page = try adapter.page(after: list.cursor)
            guard try adapter.current() == lease else { throw LocationError.stale }
            try list.append(page)
        } while !list.complete
        return list
    }

    func remove(_ id: Entry.ID, in list: Listing, on adapter: LocationAdapter,
                confirmed: Impact) throws {
        let lease = try adapter.current()
        try lease.check(.remove)
        let row = try list.entry(id, current: lease)
        guard !uncertain.contains(lease.location) else { throw LocationError.denied }
        let actual = try adapter.stat(id)
        guard confirmed == .marker || confirmed == .permanent, confirmed == row.impact,
              let version = id.version, !version.text.isEmpty,
              actual.id == id, actual.impact == confirmed
            else { throw LocationError.denied }
        do { try adapter.remove(id, lease: lease, impact: confirmed) }
        catch {
            uncertain.insert(lease.location)
            throw LocationError.reconcile
        }
    }

    func copy(_ id: Entry.ID, in list: Listing, from source: LocationAdapter,
              to destination: LocationAdapter, target: Listing, choice: String? = nil,
              readBackApproved: Bool, cancelled: () -> Bool = { false }) throws -> UInt64 {
        let src = try source.current(), dst = try destination.current()
        let row = try list.entry(id, current: src)
        try src.check(.read)
        try dst.check(.write)
        let a = src.location, b = dst.location
        let sameBucket = a == b && a.account.provider.cloud && source === destination
        guard target.complete, target.lease == dst, !uncertain.contains(b),
              a.account.provider == .local || b.account.provider == .local || sameBucket,
              !b.account.provider.cloud || !b.bucket.text.isEmpty,
              !sameBucket || choice != nil, readBackApproved else { throw LocationError.denied }
        try dst.check(.list)
        try dst.check(.read)
        let key = try list.destination(row, in: target, choice: choice)
        func check() throws {
            guard !cancelled() else { throw LocationError.cancelled }
            try src.check(.read)
            try dst.check(.write)
            try dst.check(.read)
            guard try source.current() == src, try destination.current() == dst
                else { throw LocationError.stale }
        }
        func revalidate() throws {
            try check()
            let actual = try source.stat(id)
            guard actual.id == id, actual.bytes == row.bytes,
                  actual.checksum == row.checksum || !src.rights.contains(.details),
                  id.version?.text.isEmpty == false || actual.checksum != nil && actual.checksum == row.checksum
                else { throw LocationError.stale }
        }
        try revalidate()
        let part = try destination.stage(key, lease: dst)
        var publishing = false
        defer { if !publishing { part.discard() } }
        var offset: UInt64 = 0
        var hash = SHA256()
        while offset < row.bytes {
            try check()
            let count = Int(min(1024 * 1024, row.bytes - offset))
            let data = try source.read(id, offset: offset, count: count)
            guard data.count == count else { throw LocationError.partial }
            try check()
            try part.append(data)
            hash.update(data: data)
            offset += UInt64(count)
        }
        guard try part.digest() == Data(hash.finalize()) else { throw LocationError.partial }
        try revalidate()
        publishing = true
        do { try part.publishIfAbsent() }
        catch {
            uncertain.insert(b)
            throw LocationError.reconcile
        }
        return offset
    }
}
