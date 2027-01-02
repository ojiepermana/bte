import Foundation
import SQLite3
import CryptoKit

enum ReservationError: Error { case storage, conflict, unsafe, reconcile }

func opaque(_ value: String) -> String {
    SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
}

enum Right: Int, Codable { case read, exclusive }

struct Claim: Codable {
    let owner: UUID
    let generation: Int64
    var rights: [String: Right] = [:]

    mutating func add(_ key: String, _ right: Right) {
        if rights[key] != .exclusive { rights[key] = right }
    }
}

// One short BEGIN IMMEDIATE per operation. The trusted host provisions the
// private directory once, never bootstrapping a lost registry during recovery.
final class Reservations {
    private let db: OpaquePointer

    init(directory: URL, provision: Bool = false) throws {
        var info = stat()
        guard lstat(directory.path, &info) == 0, info.st_uid == geteuid(),
              info.st_mode & S_IFMT == S_IFDIR, info.st_mode & 0o077 == 0 else {
            throw ReservationError.storage
        }
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW | (provision ? SQLITE_OPEN_CREATE : 0)
        let path = directory.appendingPathComponent("rights.sqlite").path
        guard sqlite3_open_v2(path, &handle, flags, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw ReservationError.storage
        }
        db = handle
        sqlite3_busy_timeout(db, 3000)
        try execute("PRAGMA synchronous=FULL")
        if provision {
            try execute("""
                CREATE TABLE marker(resource TEXT, owner TEXT, generation INTEGER NOT NULL,
                    access INTEGER NOT NULL, format INTEGER NOT NULL, PRIMARY KEY(resource, owner)) STRICT
                """)
            try execute("CREATE INDEX by_owner ON marker(owner)")
        }
    }

    deinit { sqlite3_close(db) }

    private func execute(_ sql: String, row: ((OpaquePointer) throws -> Void)? = nil) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK,
              let statement else { throw ReservationError.storage }
        defer { sqlite3_finalize(statement) }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW:
                guard let row else { throw ReservationError.storage }
                try row(statement)
            case SQLITE_DONE: return
            default: throw ReservationError.storage
            }
        }
    }

    func transaction<T>(_ body: () throws -> T) throws -> T {
        try execute("BEGIN IMMEDIATE")
        do {
            let result = try body()
            try execute("COMMIT")
            return result
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func requireTransaction() throws {
        guard sqlite3_get_autocommit(db) == 0 else { throw ReservationError.storage }
    }

    // SQL values below are UUIDs, integers or validated SHA256 hex strings.
    func busy(_ key: String, for right: Right) throws -> Bool {
        try requireTransaction()
        guard key.utf8.count == 64, key.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
        else { throw ReservationError.unsafe }
        var conflict = false
        try execute("SELECT format, access, generation, owner FROM marker WHERE resource='\(key)'") { s in
            if right == .exclusive || sqlite3_column_int64(s, 0) != 1 ||
                sqlite3_column_type(s, 1) != SQLITE_INTEGER || sqlite3_column_int64(s, 1) != 0 ||
                sqlite3_column_int64(s, 2) <= 0 || sqlite3_column_bytes(s, 3) != 36 {
                conflict = true
            }
        }
        return conflict
    }

    func register(_ claim: Claim) throws {
        try requireTransaction()
        guard !claim.rights.isEmpty, claim.generation > 0 else { throw ReservationError.unsafe }
        let owner = claim.owner.uuidString
        try execute("SELECT 1 FROM marker WHERE owner='\(owner)'") { _ in throw ReservationError.reconcile }
        for (key, right) in claim.rights {
            guard try !busy(key, for: right) else { throw ReservationError.conflict }
            try execute("INSERT INTO marker VALUES('\(key)','\(owner)',\(claim.generation),\(right.rawValue),1)")
        }
    }

    // The caller supplies a private receipt only after fencing the old worker.
    func verify(_ claim: Claim) throws {
        try requireTransaction()
        guard claim.generation > 0, !claim.rights.isEmpty else { throw ReservationError.reconcile }
        var remaining = claim.rights
        try execute("""
            SELECT resource, generation, access, format FROM marker
            WHERE owner='\(claim.owner.uuidString)'
            """) { s in
            guard let text = sqlite3_column_text(s, 0), sqlite3_column_bytes(s, 0) == 64,
                  let right = remaining.removeValue(forKey: String(cString: text)),
                  sqlite3_column_int64(s, 1) == claim.generation,
                  sqlite3_column_type(s, 2) == SQLITE_INTEGER,
                  sqlite3_column_int64(s, 2) == right.rawValue,
                  sqlite3_column_int64(s, 3) == 1 else { throw ReservationError.reconcile }
        }
        guard remaining.isEmpty else { throw ReservationError.reconcile }
    }

    // A terminal private receipt can outlive a rolled-back registry transaction.
    // Only finish that exact owner's release, including its generation.
    func finishRelease(_ claim: Claim) throws {
        try requireTransaction()
        var present = false
        try execute("SELECT 1 FROM marker WHERE owner='\(claim.owner.uuidString)' LIMIT 1") { _ in present = true }
        if present { try release(claim) }
    }

    func release(_ claim: Claim) throws {
        try verify(claim)
        try execute("DELETE FROM marker WHERE owner='\(claim.owner.uuidString)'")
    }
}
