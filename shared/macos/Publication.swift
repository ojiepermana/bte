import Foundation

enum ConflictChoice: String { case keepBoth, ask, skip, compare, replace }

enum Selection {
    case ready(Publication)
    case ask, skip, same, different, hold
}

struct Publication: Codable {
    let claim: Claim
    let source: LocalPath
    let partial: LocalPath
    let parent: LocalPath
    let name: String

    private static func occupied(_ parent: LocalPath) throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: parent.path).map(LocalPath.fold))
    }

    private static func candidate(_ base: String, _ index: Int) -> String {
        if index == 0 { return base }
        let suffix = " (\(index))"
        guard let dot = base.lastIndex(of: "."), dot != base.startIndex else { return base + suffix }
        return String(base[..<dot]) + suffix + String(base[dot...])
    }

    // Inside one transaction. The host persists a ready receipt before
    // acknowledging the job. A failed commit cannot authorize an effect.
    static func select(in db: Reservations, root: String, input: String, staging: String,
                       destination: String, requested: String,
                       policy: ConflictChoice = .keepBoth) throws -> Selection {
        let source = try LocalPath(root: root, relative: input)
        let partial = try LocalPath(root: root, relative: staging)
        let parent = try LocalPath(root: root, relative: destination)
        try source.validateDestination(parent)
        guard !source.directory, !partial.directory, partial.links == 1,
              source.object != partial.object else { throw ReservationError.unsafe }
        let entries = try occupied(parent)
        var claim = Claim(owner: UUID(), generation: 1)
        source.protect(.read, in: &claim)
        partial.protect(.exclusive, in: &claim)
        parent.protect(.read, in: &claim)
        for index in 0...9999 {
            let name = candidate(requested, index)
            try LocalPath.validate(name)
            let slot = parent.slot(name)
            let path = parent.path + "/" + name
            var info = stat()
            let exists = lstat(path, &info) == 0
            if exists {
                let target = try LocalPath(root: parent.path, relative: name)
                guard target.object != source.object, target.object != partial.object else {
                    throw ReservationError.unsafe
                }
            } else if errno != ENOENT { throw ReservationError.unsafe }
            let reserved = try db.busy(slot, for: .exclusive)
            if exists || entries.contains(LocalPath.fold(name)) || reserved {
                switch policy {
                case .keepBoth: continue
                case .ask: return .ask
                case .skip: return .skip
                case .compare:
                    guard exists else { return .hold }
                    let target = try LocalPath(root: parent.path, relative: name)
                    guard !target.directory else { return .hold }
                    var reads = Claim(owner: claim.owner, generation: claim.generation)
                    source.protect(.read, in: &reads)
                    target.protect(.read, in: &reads)
                    for key in reads.rights.keys {
                        if try db.busy(key, for: .read) { return .hold }
                    }
                    // Stay inside the writer transaction until both reads finish.
                    let equal = FileManager.default.contentsEqual(atPath: source.path, andPath: target.path)
                    return equal ? .same : .different
                case .replace: return .hold // No conditional replacement primitive.
                }
            }
            claim.add(slot, .exclusive)
            try db.register(claim)
            return .ready(Publication(claim: claim, source: source, partial: partial,
                                      parent: parent, name: name))
        }
        throw ReservationError.conflict
    }

    // Trusted worker fences previous executions, verifies bytes and controls
    // the tree throughout this transaction. A durable open intent is never
    // replayed automatically, even if the destination later disappears.
    func publish(in db: Reservations, controlled: Bool,
                 verifyContent: (String, String) throws -> Bool,
                 recordIntent: () throws -> Void) throws {
        guard controlled else { throw ReservationError.unsafe }
        try db.verify(claim)
        try LocalPath.validate(name)
        let current = try LocalPath(root: parent.path, relative: "")
        let filled = try LocalPath(root: partial.path, relative: "")
        guard current.objects == parent.objects, current.directory,
              try LocalPath(root: source.path, relative: "") == source,
              filled.objects == partial.objects, filled.slots == partial.slots,
              !filled.directory, filled.links == 1,
              try !Self.occupied(current).contains(LocalPath.fold(name)) else {
            throw ReservationError.reconcile
        }
        var expected = Claim(owner: claim.owner, generation: claim.generation)
        source.protect(.read, in: &expected)
        partial.protect(.exclusive, in: &expected)
        parent.protect(.read, in: &expected)
        expected.add(parent.slot(name), .exclusive)
        guard expected.rights == claim.rights else { throw ReservationError.reconcile }
        // Filling changes size and timestamps. Verify the final revision
        // only after validating the original exclusive object's identity.
        guard try verifyContent(source.path, filled.path),
              try LocalPath(root: source.path, relative: "") == source,
              try LocalPath(root: filled.path, relative: "") == filled else {
            throw ReservationError.reconcile
        }
        try recordIntent()
        let target = parent.path + "/" + name
        guard renamex_np(partial.path, target, UInt32(RENAME_EXCL)) == 0 else {
            throw ReservationError.reconcile
        }
    }
}
