#if BTFS_VOLUME
import Foundation

// Keep the selected panel direction and volume identity frozen across every
// callback, including resume. Never reinterpret a missing mount as local.
struct VolumeRoute {
    let external: VolumeRoot
    let upload: Bool
    let owner: UUID
    let generation: UInt64

    func run(_ transfer: VolumeTransfer, saved: VolumeReceipt?, shareID: String?,
             controlled: Bool, allowed: (VolumeTransfer.Access, Int) -> Bool,
             checkpoint: (VolumeReceipt) throws -> Void) throws -> VolumeReceipt {
        guard external.kind != .local, transfer.owner == owner, transfer.generation == generation,
              (upload ? transfer.target : transfer.source) == external,
              (upload ? transfer.source : transfer.target).kind == .local
            else { throw LocationError.stale }
        return try transfer.run(saved: saved, shareID: shareID, controlled: controlled,
                                permit: allowed, checkpoint: checkpoint)
    }
}
#endif
