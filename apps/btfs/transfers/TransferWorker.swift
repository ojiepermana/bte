#if BTE_LOCAL_QUALIFICATION && BTFS_TRANSFER
import Foundation

// A single worker owns each private batch directory. The immutable manifest
// maps source journal route numbers to exact target identities across restarts.
final class TransferWorker {
    struct Access {
        let source: () throws -> Lease
        let exclusive: (LocalPath) -> Bool
        let endpoint: (Location) throws -> TransferEndpoint
        let policy: ([UInt64]) throws -> String
    }

    enum Phase: String {
        case ready = "Kirim atau lanjutkan"
        case uncertain = "Periksa hasil"
        case verified = "Terverifikasi"
    }

    let plan: TransferPlan
    private let directory: URL
    private let access: Access
    private let rights: Reservations
    private let lock: FileHandle

    init(directory: URL, rights: Reservations, access: Access, accepting proposal: TransferPlan? = nil,
         checkpoint: (Int) throws -> Void = { _ in }) throws {
        var info = stat()
        guard lstat(directory.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
              info.st_uid == geteuid(), info.st_mode & 0o077 == 0 else { throw ReservationError.storage }
        let fd = open(directory.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw ReservationError.storage }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw ReservationError.conflict }
        lock = handle
        self.directory = directory
        self.rights = rights
        self.access = access
        let manifest = directory.appendingPathComponent("plan.json")
        if let proposal {
            guard try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty
                else { throw ReservationError.conflict }
            plan = proposal
            try checkSource()
            if plan.mode != .copy { try access.source().check(.remove) }
            try JSONEncoder().encode(plan).write(to: manifest, options: .withoutOverwriting)
            var claims = [Claim]()
            for (i, file) in plan.files.enumerated() {
                let routes = file.targets.enumerated().map {
                    SourceRoute(id: UInt64($0.offset + 1), versioned: $0.element.location.account.provider.cloud)
                }
                let book = try ledger(i, create: true)
                let row = try book.prepare([SourcePlan(id: 1, mode: plan.mode, duration: plan.duration, routes: routes)],
                                           controlled: access.exclusive(file.revision))
                guard row.source == file.revision, row.hash == file.digest else { throw LocationError.stale }
                claims.append(row.claim)
            }
            try checkSource()
            if plan.mode != .copy {
                try access.source().check(.remove)
                guard plan.files.allSatisfy({ access.exclusive($0.revision) }) else { throw LocationError.denied }
            }
            // A crash before COMMIT rolls back every read claim, even when
            // the marker was written. Recovery also checks the private receipts.
            try rights.transaction {
                for (i, file) in plan.files.enumerated() {
                    guard try LocalPath(root: plan.root, relative: file.relative) == file.revision
                        else { throw LocationError.stale }
                    if plan.mode != .copy {
                        var claim = Claim(owner: UUID(), generation: 1)
                        file.revision.protect(.exclusive, in: &claim)
                        for (key, right) in claim.rights {
                            if try rights.busy(key, for: right) { throw ReservationError.conflict }
                        }
                    }
                    try rights.register(claims[i])
                    try checkpoint(i)
                }
                try mark("accepted-" + sourceDigest(manifest.path))
                try checkpoint(claims.count)
            }
        } else {
            plan = try JSONDecoder().decode(TransferPlan.self, from: Data(contentsOf: manifest))
            guard try marked("accepted-" + sourceDigest(manifest.path)) else { throw ReservationError.reconcile }
            for i in plan.files.indices { _ = try status(i) }
        }
    }

    private func marked(_ name: String) throws -> Bool {
        var info = stat()
        if lstat(directory.appendingPathComponent(name).path, &info) == 0 { return true }
        guard errno == ENOENT else { throw ReservationError.storage }
        return false
    }

    private func mark(_ name: String) throws {
        try Data().write(to: directory.appendingPathComponent(name), options: .withoutOverwriting)
        guard fsync(lock.fileDescriptor) == 0 else { throw ReservationError.storage }
    }

    private func ledger(_ i: Int, create: Bool = false) throws -> SourceCleanup {
        try SourceCleanup(rights: rights, journal: directory.appendingPathComponent("file-\(i).sqlite"),
                          root: plan.root, name: plan.files[i].relative, create: create)
    }

    func status(_ i: Int) throws -> SourceRecord {
        guard plan.files.indices.contains(i) else { throw LocationError.stale }
        let row = try ledger(i).status()
        let file = plan.files[i]
        guard row.source == file.revision, row.hash == file.digest, row.plans.count == 1,
              row.plans[0].mode == plan.mode, row.plans[0].duration == plan.duration,
              row.plans[0].routes.count == file.targets.count else { throw ReservationError.reconcile }
        return row
    }

    func phases(_ i: Int) throws -> [Phase] {
        let routes = try status(i).plans[0].routes
        return try routes.indices.map { j in
            if routes[j].verified > 0 { return .verified }
            return try marked(plan.files[i].targets[j].operation.uuidString) ? .uncertain : .ready
        }
    }

    private func checkSource() throws {
        let lease = try access.source()
        try lease.check(.read)
        guard lease.location == plan.source else { throw LocationError.stale }
    }

    private func validate(_ file: TransferFile) throws {
        try checkSource()
        guard try LocalPath(root: plan.root, relative: file.relative) == file.revision,
              try sourceDigest(file.revision.path) == file.digest,
              try LocalPath(root: plan.root, relative: file.relative) == file.revision
            else { throw LocationError.stale }
    }

    private func observe(_ file: TransferFile, _ target: TransferTarget) throws -> TransferProof {
        let adapter = try access.endpoint(target.location)
        let lease = try adapter.current()
        try lease.check(.read)
        guard lease.location == target.location else { throw LocationError.stale }
        let proof = try adapter.inspect(target, lease: lease)
        try lease.check(.read)
        guard try adapter.current() == lease, proof.target == target,
              proof.bytes == file.bytes, proof.digest == file.digest,
              target.location.account.provider.cloud ? !(proof.version ?? "").isEmpty : proof.version == nil
            else { throw LocationError.reconcile }
        return proof
    }

    // One stale revision or an unavailable destination must not stop siblings.
    // Uncertain routes require a separate, explicit read-only command.
    func sendReady(now: () -> UInt64) -> [UUID: Error] {
        var held = [UUID: Error]()
        for (i, file) in plan.files.enumerated() {
            for (j, target) in file.targets.enumerated() {
                do {
                    if try phases(i)[j] == .ready { try run(i, j, action: .ready, now: now) }
                } catch { held[target.operation] = error }
            }
        }
        return held
    }

    func run(_ i: Int, _ j: Int, action: Phase, now: () -> UInt64) throws {
        let phases = try phases(i)
        guard phases.indices.contains(j), phases[j] == action, action != .verified,
              try status(i).state == "open" else { throw LocationError.stale }
        let file = plan.files[i], target = file.targets[j]
        if action == .ready {
            try validate(file)
            let adapter = try access.endpoint(target.location)
            let lease = try adapter.current()
            func check() throws {
                try checkSource()
                try lease.check(.write)
                try lease.check(.read)
                guard lease.location == target.location, try adapter.current() == lease,
                      try LocalPath(root: plan.root, relative: file.relative) == file.revision
                    else { throw LocationError.stale }
            }
            try check()
            guard try adapter.remainingCapacity() >= file.bytes else { throw ReservationError.storage }
            try adapter.stage(file, to: target, lease: lease, check: check)
            try validate(file)
            try check()
            try mark(target.operation.uuidString)
            try adapter.publishIfAbsent(target, lease: lease)
        }
        let proof = try observe(file, target)
        try ledger(i).record(route: UInt64(j + 1), digest: proof.digest, version: proof.version,
                             utc: now(), veto: false)
        if try marked("keep-\(i)") { try decide(i, .cancelRetention, now: now()) }
    }

    enum Decision { case evaluate, cancelRetention, retryDeletion, releaseCopy }

    @discardableResult
    func decide(_ i: Int, _ decision: Decision, now: UInt64,
                event: (String) throws -> Void = { _ in }) throws -> SourceRecord {
        let row = try status(i)
        guard (plan.mode == .copy) == (decision == .releaseCopy), decision != .cancelRetention || plan.mode == .retain else {
            throw LocationError.denied
        }
        let file = plan.files[i]
        if decision == .releaseCopy {
            guard row.plans[0].routes.allSatisfy({ $0.verified > 0 && !$0.veto })
                else { throw LocationError.partial }
            return try ledger(i).perform(.release(1), id: UUID(), expected: row.sequence, now: now,
                authorized: { (try? self.checkSource()) != nil }, controlled: { false },
                observe: { _ in throw LocationError.denied }, policy: access.policy, event: event)
        }
        // Cancel only deletion. Outstanding uploads must still be able to
        // record their proofs, which requires an open source journal.
        let keep = "keep-\(i)"
        if decision == .cancelRetention, try !marked(keep) { try mark(keep) }
        let cancelled = try marked(keep)
        if cancelled && row.plans[0].routes.contains(where: { $0.verified == 0 }) { return row }
        let command: SourceCleanup.Command = cancelled ? .keep :
            (decision == .retryDeletion ? .retry : .clean)
        return try ledger(i).perform(command, id: UUID(), expected: row.sequence, now: now,
            authorized: {
                if cancelled { return true }
                guard let lease = try? self.access.source(), lease.location == self.plan.source,
                      (try? lease.check(.read)) != nil else { return false }
                return (try? lease.check(.remove)) != nil
            }, controlled: { self.access.exclusive(file.revision) }, observe: { route in
                guard route.id > 0, route.id <= file.targets.count else { throw LocationError.stale }
                let proof = try self.observe(file, file.targets[Int(route.id - 1)])
                return (proof.digest, proof.version)
            }, policy: access.policy, event: event)
    }
}
#endif
