#if BTFS_QUALIFICATION && BTFS_TRANSFER && BTE_LOCAL_QUALIFICATION
import Foundation
import CryptoKit

// Connect 022's private location store to the per-file worker. A provider
// without a proven checkpoint always restarts its unpublished part from zero.
final class QualificationEndpoint: TransferEndpoint {
    let store: QualificationStore
    private var staged: (TransferTarget, PrivatePart)?

    init(_ store: QualificationStore) { self.store = store }
    deinit { staged?.1.discard() }

    func current() throws -> Lease { try store.current() }

    func remainingCapacity() throws -> UInt64 {
        let attributes = try FileManager.default.attributesOfFileSystem(forPath: store.root.path)
        guard let free = attributes[.systemFreeSize] as? UInt64 else { throw ReservationError.storage }
        return free
    }

    func stage(_ file: TransferFile, to target: TransferTarget, lease: Lease,
               check: () throws -> Void) throws {
        staged?.1.discard()
        staged = nil
        let part = try store.transferPart(target, lease: lease)
        defer { if staged == nil { part.discard() } }
        let fd = open(file.revision.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { throw LocationError.stale }
        let input = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? input.close() }
        var remaining = file.bytes
        while remaining > 0 {
            try check()
            guard let data = try input.read(upToCount: Int(min(remaining, 1 << 20))), !data.isEmpty
                else { throw LocationError.partial }
            try part.append(data)
            remaining -= UInt64(data.count)
        }
        guard try part.digest().map({ String(format: "%02x", $0) }).joined() == file.digest
            else { throw LocationError.stale }
        staged = (target, part)
    }

    func publishIfAbsent(_ target: TransferTarget, lease: Lease) throws {
        guard let (binding, part) = staged, target == binding, try current() == lease
            else { throw LocationError.stale }
        staged = nil
        try part.publishIfAbsent()
    }

    func inspect(_ target: TransferTarget, lease: Lease) throws -> TransferProof {
        let list = try Locations().browse(store)
        let rows = list.rows.filter { $0.id.key == target.key }
        guard lease == list.lease, lease.location == target.location, rows.count == 1,
              let row = rows.first, row.metadata["operation"] == target.operation.uuidString,
              let blob = store.entries[row.id] else { throw LocationError.reconcile }
        return TransferProof(target: target, digest: try sourceDigest(blob.url.path), bytes: row.bytes,
                             version: target.location.account.provider.cloud ? row.id.version?.text : nil)
    }
}
#endif
