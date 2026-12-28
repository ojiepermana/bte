import Foundation
import CryptoKit

private let block: UInt64 = 1 << 20

private func length(_ path: String) throws -> UInt64 {
    var info = stat()
    guard lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
          info.st_size >= 0 else { throw ReservationError.unsafe }
    return UInt64(info.st_size)
}

private func hex(_ hash: SHA256) -> String {
    hash.finalize().map { String(format: "%02x", $0) }.joined()
}

// A short read advances only by the bytes actually returned.
private func consume(_ input: FileHandle, count: UInt64,
                     visit: (Data) throws -> Void) throws {
    var left = count
    while left > 0 {
        try autoreleasepool {
            guard let data = try input.read(upToCount: Int(min(block, left))),
                  !data.isEmpty else { throw ReservationError.reconcile }
            try visit(data)
            left -= UInt64(data.count)
        }
    }
}

private func digest(_ path: String, count: UInt64) throws -> SHA256 {
    let file = try FileHandle(forReadingFrom: URL(fileURLWithPath: path))
    defer { try? file.close() }
    var hash = SHA256()
    try consume(file, count: count) { hash.update(data: $0) }
    return hash
}

struct LocalEvidence: Codable {
    enum Result: String, Codable { case unverified, verified, isolated }
    let version: LocalPath
    let method: String
    let algorithm: String
    let bytes: UInt64
    let expected: String
    let observed: String?
    let utc: String
    let result: Result
}

private struct CopyRecord: Codable {
    let format: Int
    let plan: Publication
    let size: UInt64
    let expected: String
    var end: UInt64 = 0
    var prefix = hex(SHA256())
    var intent = false
    var evidence: LocalEvidence?
}

// Trusted host owns this stable tree for the duration of each call.
// Each job has a fresh private directory beside input and output.
struct LocalCopy {
    enum Boundary: String { case written, flushed, checkpoint, intent, renamed }
    let root: String
    let job: String
    let db: Reservations
    let spaceLimit: UInt64?
    let clock: () -> TimeInterval
    let boundary: (Boundary) throws -> Void

    private var journal: URL { URL(fileURLWithPath: root + "/" + job + "/copy.json") }

    init(root: String, job: String, db: Reservations, controlled: Bool, spaceLimit: UInt64? = nil,
         clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
         boundary: @escaping (Boundary) throws -> Void = { _ in }) throws {
        try LocalPath.validate(job)
        let work = try LocalPath(root: root, relative: job)
        var info = stat()
        guard controlled, work.directory, lstat(work.path, &info) == 0,
              info.st_uid == geteuid(), info.st_mode & 0o077 == 0 else {
            throw ReservationError.unsafe
        }
        for name in ["input", "output", "shared"] {
            let dir = try LocalPath(root: root, relative: name)
            var other = stat()
            guard dir.directory, dir.object != work.object,
                  lstat(dir.path, &other) == 0, other.st_dev == info.st_dev else {
                throw ReservationError.unsafe
            }
        }
        self.spaceLimit = spaceLimit
        self.root = root
        self.job = job
        self.db = db
        self.clock = clock
        self.boundary = boundary
    }

    func list() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root + "/input").sorted()
    }

    private func save(_ record: CopyRecord) throws {
        try JSONEncoder().encode(record).write(to: journal, options: .atomic)
    }

    func start(input: String, requested: String) throws {
        try LocalPath.validate(input)
        try LocalPath.validate(requested)
        try db.transaction {
            let folder = journal.deletingLastPathComponent().path
            guard try FileManager.default.contentsOfDirectory(atPath: folder).isEmpty else {
                throw ReservationError.conflict
            }
            let staging = job + "/partial"
            let fd = open(root + "/" + staging, O_WRONLY | O_CREAT | O_EXCL, 0o600)
            guard fd >= 0, close(fd) == 0 else { throw ReservationError.storage }
            guard case let .ready(plan) = try Publication.select(in: db, root: root,
                input: "input/" + input, staging: staging, destination: "output", requested: requested)
            else { throw ReservationError.conflict }
            let size = try length(plan.source.path)
            let expected = try hex(digest(plan.source.path, count: size))
            guard try LocalPath(root: plan.source.path, relative: "") == plan.source else {
                throw ReservationError.reconcile
            }
            try save(CopyRecord(format: 1, plan: plan, size: size, expected: expected))
        }
    }

    private func fill(_ record: inout CopyRecord) throws {
        let plan = record.plan
        let part = try LocalPath(root: plan.partial.path, relative: "")
        guard part.objects == plan.partial.objects, part.links == 1, !part.directory,
              record.end <= record.size, try length(part.path) >= record.end else {
            throw ReservationError.reconcile
        }
        var hash = try digest(part.path, count: record.end)
        guard hex(hash) == record.prefix else { throw ReservationError.reconcile }
        let input = try FileHandle(forReadingFrom: URL(fileURLWithPath: plan.source.path))
        defer { try? input.close() }
        let output = try FileHandle(forWritingTo: URL(fileURLWithPath: part.path))
        defer { try? output.close() }
        try output.truncate(atOffset: record.end)
        let attrs = try FileManager.default.attributesOfFileSystem(forPath: part.path)
        guard let free = attrs[.systemFreeSize] as? NSNumber,
              min(spaceLimit ?? UInt64.max, free.uint64Value) >= record.size - record.end else { throw ReservationError.storage }
        var offset = record.end
        try input.seek(toOffset: offset)
        try output.seek(toOffset: offset)
        var last = clock()
        try consume(input, count: record.size - offset) { data in
            try output.write(contentsOf: data)
            try boundary(.written)
            hash.update(data: data)
            offset += UInt64(data.count)
            let now = clock()
            if offset == record.size || offset - record.end >= 16 << 20 || now - last >= 2 {
                try output.synchronize()
                try boundary(.flushed)
                record.end = offset
                record.prefix = hex(hash)
                try save(record)
                try boundary(.checkpoint)
                last = now
            }
        }
        try output.synchronize()
    }

    func resume(readBack: Bool,
                assess: (UInt64, Date, String, String?) throws -> LocalEvidence.Result) throws -> LocalEvidence {
        try db.transaction {
            var record = try JSONDecoder().decode(CopyRecord.self, from: Data(contentsOf: journal))
            let plan = record.plan
            guard record.format == 1, plan.partial.path == root + "/" + job + "/partial",
                  plan.parent.path == root + "/output",
                  try LocalPath(root: plan.parent.path, relative: "").objects == plan.parent.objects
            else { throw ReservationError.reconcile }
            try db.verify(plan.claim)
            let recovering = record.intent && record.evidence == nil
            if !record.intent {
                guard try LocalPath(root: plan.source.path, relative: "") == plan.source,
                      try hex(digest(plan.source.path, count: record.size)) == record.expected
                else { throw ReservationError.reconcile }
                try fill(&record)
                try plan.publish(in: db, controlled: true, verifyContent: { _, path in
                    try length(path) == record.size && hex(digest(path, count: record.size)) == record.expected
                }) {
                    record.intent = true
                    try save(record)
                    try boundary(.intent)
                }
                try boundary(.renamed)
            }
            var info = stat()
            guard lstat(plan.partial.path, &info) != 0, errno == ENOENT,
                  !recovering || readBack else { throw ReservationError.reconcile }
            let target = try LocalPath(root: plan.parent.path, relative: plan.name)
            guard target.object == plan.partial.object, target.links == 1,
                  try length(target.path) == record.size else { throw ReservationError.reconcile }
            if let prior = record.evidence {
                guard prior.version == target else { throw ReservationError.reconcile }
                if prior.result != .unverified || !readBack { return prior }
            }
            let observed = readBack ? try hex(digest(target.path, count: record.size)) : nil
            guard try LocalPath(root: target.path, relative: "") == target else {
                throw ReservationError.reconcile
            }
            let now = Date()
            let evidence = LocalEvidence(version: target, method: readBack ? "readBack" : "size",
                algorithm: readBack ? "SHA256" : "none", bytes: record.size,
                expected: record.expected, observed: observed,
                utc: ISO8601DateFormatter().string(from: now),
                result: try assess(record.size, now, record.expected, observed))
            record.evidence = evidence
            try save(record)
            return evidence
        }
    }
}
