#if BTE_LOCAL_QUALIFICATION
import Foundation
import CryptoKit
import SQLite3

// One private append-only journal for a frozen batch on a single revision.
// The host must control all writers to this tree, including during readback.
// A cooperative Reservations lock alone cannot exclude unrelated processes.
struct SourceRoute: Codable {
    let id: UInt64
    let versioned: Bool
    var version: String?
    var verified: UInt64 = 0
    var veto = false
}

struct SourcePlan: Codable {
    enum Mode: UInt64, Codable { case copy = 1, move, retain }
    let id: UInt64
    let mode: Mode
    let duration: UInt64
    var released = false
    var routes: [SourceRoute]
}

struct SourceRecord: Codable {
    let source: LocalPath
    let hash: String
    var claim: Claim
    var plans: [SourcePlan]
    var sequence: UInt64 = 1
    var state = "open"
    var decision = ""
    var paused = false
    var cancelled = false
    var commands = [UUID: String]()
}

private func requireSource(_ ok: Bool) throws {
    if !ok { throw ReservationError.unsafe }
}

func sourceDigest(_ path: String) throws -> String {
    let fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
    guard fd >= 0 else { throw ReservationError.unsafe }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    defer { try? file.close() }
    var info = stat()
    try requireSource(fstat(fd, &info) == 0 && info.st_mode & S_IFMT == S_IFREG)
    var hash = SHA256()
    while let data = try file.read(upToCount: 1 << 20), !data.isEmpty { hash.update(data: data) }
    return hash.finalize().map { String(format: "%02x", $0) }.joined()
}

final class SourceCleanup {
    private let rights: Reservations
    private let db: OpaquePointer
    private let root: String
    private let name: String

    init(rights: Reservations, journal: URL, root: String, name: String, create: Bool) throws {
        self.rights = rights
        self.root = root
        self.name = name
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW | (create ? SQLITE_OPEN_CREATE : 0)
        guard sqlite3_open_v2(journal.path, &handle, flags, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw ReservationError.storage
        }
        db = handle
        try requireSource(sqlite3_exec(db, "PRAGMA synchronous=FULL", nil, nil, nil) == SQLITE_OK)
        if create {
            try requireSource(sqlite3_exec(db, "CREATE TABLE history(entry BLOB NOT NULL) STRICT",
                                           nil, nil, nil) == SQLITE_OK)
        }
    }

    deinit { sqlite3_close(db) }

    private func save(_ record: SourceRecord) throws {
        let data = try JSONEncoder().encode(record)
        var statement: OpaquePointer?
        try requireSource(sqlite3_prepare_v2(db, "INSERT INTO history VALUES(?)", -1, &statement, nil) == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        try data.withUnsafeBytes { buffer in
            try requireSource(sqlite3_bind_blob(statement, 1, buffer.baseAddress, Int32(buffer.count),
                                                unsafeBitCast(-1, to: sqlite3_destructor_type.self)) == SQLITE_OK)
            try requireSource(sqlite3_step(statement) == SQLITE_DONE)
        }
    }

    private func latest() throws -> SourceRecord {
        var statement: OpaquePointer?
        let sql = "SELECT entry FROM history ORDER BY rowid DESC LIMIT 1"
        try requireSource(sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW, let bytes = sqlite3_column_blob(statement, 0)
        else { throw ReservationError.storage }
        let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
        let row = try JSONDecoder().decode(SourceRecord.self, from: data)
        if row.state == "released" {
            try requireSource(!row.plans.isEmpty && row.plans.allSatisfy { plan in
                plan.mode == .copy && plan.released && !plan.routes.isEmpty &&
                    plan.routes.allSatisfy { $0.verified > 0 && !$0.veto }
            })
            try rights.finishRelease(row.claim)
        } else if row.state != "deleted" { try rights.verify(row.claim) }
        return row
    }

    // Fence older private backups when the host changes a source obligation.
    // A crash between the two commits requires reconciliation on mismatch.
    private func saveProtection(_ row: inout SourceRecord) throws {
        let previous = row.claim
        guard previous.generation < Int64.max else { throw ReservationError.reconcile }
        try rights.release(previous)
        row.claim = Claim(owner: previous.owner, generation: previous.generation + 1, rights: previous.rights)
        try rights.register(row.claim)
        try save(row)
    }

    func status() throws -> SourceRecord {
        try rights.transaction { try latest() }
    }

    func accept(_ plans: [SourcePlan], controlled: Bool) throws {
        try rights.transaction {
            let row = try prepare(plans, controlled: controlled)
            try rights.register(row.claim)
        }
    }

    // A prepared journal is unusable until its exact claim is registered.
    // Batch owners may prepare many journals before the short writer transaction.
    func prepare(_ plans: [SourcePlan], controlled: Bool) throws -> SourceRecord {
        var statement: OpaquePointer?
        try requireSource(sqlite3_prepare_v2(db, "SELECT 1 FROM history LIMIT 1", -1, &statement, nil) == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        try requireSource(sqlite3_step(statement) == SQLITE_DONE)
        let source = try LocalPath(root: root, relative: name)
        let routes = plans.flatMap(\.routes)
        try requireSource(!source.directory && !plans.isEmpty && Set(plans.map(\.id)).count == plans.count &&
            Set(routes.map(\.id)).count == routes.count && routes.allSatisfy {
                $0.id > 0 && $0.verified == 0 && $0.version == nil && !$0.veto
            } && plans.allSatisfy {
                $0.id > 0 && !$0.routes.isEmpty && !$0.released &&
                ($0.mode == .copy || (controlled && source.links == 1)) &&
                (($0.mode == .retain) == ($0.duration > 0))
            })
        var claim = Claim(owner: UUID(), generation: 1)
        source.protect(.read, in: &claim)
        let hash = try sourceDigest(source.path)
        try requireSource(try LocalPath(root: root, relative: name) == source)
        let row = SourceRecord(source: source, hash: hash, claim: claim, plans: plans)
        try save(row)
        return row
    }

    // Route IDs are unique within this batch and identify immutable host
    // bindings. The trusted worker supplies a full result or a durable veto.
    func record(route: UInt64, digest: String?, version: String?, utc: UInt64, veto: Bool) throws {
        try rights.transaction {
            var row = try latest()
            try requireSource(row.state == "open")
            for i in row.plans.indices {
                guard let j = row.plans[i].routes.firstIndex(where: { $0.id == route }) else { continue }
                var result = row.plans[i].routes[j]
                if veto { result.veto = true }
                if let digest {
                    try requireSource(digest == row.hash && utc > 0 && result.verified == 0 &&
                        (result.versioned ? !(version ?? "").isEmpty : version == nil))
                    result.verified = utc
                    result.version = version
                } else { try requireSource(veto) }
                row.plans[i].routes[j] = result
                row.sequence += 1
                try saveProtection(&row)
                return
            }
            throw ReservationError.unsafe
        }
    }

    enum Command: Equatable { case keep, release(UInt64), clean, retry, pause, resume, cancel }

    func perform(_ command: Command, id: UUID, expected: UInt64, now: UInt64,
                 authorized: () -> Bool, controlled: () -> Bool,
                 observe: (SourceRoute) throws -> (digest: String?, version: String?),
                 policy: ([UInt64]) throws -> String, event: (String) throws -> Void) throws -> SourceRecord {
        try rights.transaction {
            var row = try latest()
            try requireSource(authorized())
            let token = "\(command)/\(expected)"
            if let prior = row.commands[id] {
                try requireSource(prior == token)
                return row
            }
            if row.sequence != expected || ["deleted", "kept", "uncertain", "released"].contains(row.state) { return row }
            row.commands[id] = token
            row.sequence += 1
            func sameSource() throws -> Bool {
                guard controlled(), authorized(), row.source.links == 1,
                      try LocalPath(root: root, relative: name) == row.source,
                      try sourceDigest(row.source.path) == row.hash else { return false }
                return try LocalPath(root: root, relative: name) == row.source
            }
            let protecting = command == .keep || command == .pause || command == .cancel
            if row.state == "intent" && (protecting || command == .retry) {
                var info = stat()
                if lstat(row.source.path, &info) != 0 && errno == ENOENT {
                    row.state = "uncertain"
                    try saveProtection(&row)
                    return row
                }
            }
            // Retire the prior deletion decision under the writer lock. An
            // interrupted unlink needs proof that the frozen revision survived.
            if protecting && (row.state == "intent" || row.state == "failed") {
                if row.state == "intent" { try requireSource(try sameSource()) }
                row.state = "open"
                row.decision = ""
            }
            if command == .pause || command == .resume || command == .cancel {
                try requireSource(row.state == "open" && !row.cancelled)
                row.cancelled = command == .cancel
                row.paused = command == .pause
                try saveProtection(&row)
                return row
            }
            if command == .keep {
                row.state = "kept"
                try saveProtection(&row)
                return row
            }
            if case let .release(plan) = command {
                guard row.state == "open", let i = row.plans.firstIndex(where: { $0.id == plan && $0.mode == .copy })
                else { throw ReservationError.unsafe }
                row.plans[i].released = true
                if row.plans.count == 1 && row.plans[i].routes.allSatisfy({ $0.verified > 0 && !$0.veto }) {
                    row.state = "released"
                    try save(row)
                    try rights.release(row.claim)
                    return row
                }
                try saveProtection(&row)
                return row
            }
            try requireSource((command == .clean && row.state == "open") ||
                              (command == .retry && ["intent", "failed"].contains(row.state)))
            func evaluate() throws -> String {
                var values: [UInt64] = [now, controlled() ? 1 : 0, 1]
                for plan in row.plans {
                    values += [plan.id, plan.mode.rawValue, plan.duration, plan.released ? 1 : 0, UInt64(plan.routes.count)]
                    for route in plan.routes {
                        var check: UInt64 = 0
                        if route.verified > 0, let fresh = try? observe(route) {
                            if route.versioned {
                                if let version = route.version, fresh.version == version { check = 1 }
                            } else if fresh.digest == row.hash { check = 2 }
                        }
                        values += [route.id, route.verified, (route.veto || row.paused || row.cancelled) ? 1 : 0, route.versioned ? 1 : 0, check]
                    }
                }
                return try policy(values)
            }
            row.decision = try evaluate()
            if row.decision.hasPrefix("delete ") {
                try requireSource(try sameSource())
                var exclusive = Claim(owner: row.claim.owner, generation: row.claim.generation)
                row.source.protect(.exclusive, in: &exclusive)
                // An exception or process death rolls the upgrade back to read.
                try rights.release(row.claim)
                try rights.register(exclusive)
                row.state = "intent"
                try save(row)
                do {
                    try event("before")
                    try requireSource(try evaluate() == row.decision)
                    try requireSource(try sameSource())
                    try requireSource(unlink(row.source.path) == 0)
                } catch {
                    row.state = "failed"
                    try save(row)
                    throw error
                }
                try event("after")
                row.state = "deleted"
                try rights.release(exclusive)
            }
            try save(row)
            return row
        }
    }
}
#endif
