import Foundation
import CryptoKit

enum StageError: Error { case held, space }

private func ensureStage(_ condition: Bool) throws {
    guard condition else { throw StageError.held }
}

// Opaque byte strings are canonical host bindings. They include account,
// endpoint, profile and permission scope. Never store credentials here.
struct StagePlan: Codable, Equatable {
    let owner: UUID
    let source, revision: Data
    let destinations: [Data]
    let size, approvedLimit: UInt64?

    func ceiling() throws -> UInt64 {
        try ensureStage(!source.isEmpty && !revision.isEmpty && !destinations.isEmpty &&
                        !destinations.contains(Data()) && Set(destinations).count == destinations.count)
        if let size {
            try ensureStage(size <= approvedLimit ?? UInt64.max)
            return size
        }
        guard let approvedLimit, approvedLimit > 0 else { throw StageError.held }
        return approvedLimit
    }
}

// One instance per frozen read group. The reader checks current rights and
// stable revision, then streams at most limit bytes to the borrowed descriptor.
// The writer owns its protocol journal and returns only a verified publication.
struct StageAdapter {
    let plan: StagePlan
    let checkRead: (_ frozenSize: UInt64?) throws -> Void
    let checkWrite: (Int) throws -> Void
    let read: (_ fd: Int32, _ limit: UInt64) throws -> Void
    let verify: (_ source: URL, _ sha: Data) throws -> Void
    let publish: (_ index: Int, _ operation: UUID, _ source: URL, _ sha: Data) throws -> Data
    let checkProof: (_ index: Int, _ operation: UUID, _ bytes: UInt64, _ proof: Data) throws -> Void
}

struct StageClaim {
    let reserved, allocated: UInt64
}

private struct StageCopy: Codable, Equatable {
    let plan: StagePlan
    let inode: UInt64
    let birth: String
    let ceiling: UInt64
    let operations: [UUID]
    var receipts: [Data?]
    var pending: UUID?
    var size: UInt64?
    var sha: Data?
    var releasing = false
    var released = false

    var complete: Bool { receipts.allSatisfy { $0?.isEmpty == false } }
}

private struct StageLedger: Codable {
    let format: Int
    let volume: String
    let directory: UInt64
    let margin: UInt64
    var copies: [StageCopy]
}

// The host provisions a single private, stable directory per volume. Holding
// its lock for the whole operation also excludes cleanup while any reader runs.
struct Staging {
    let root: URL
    let volume: String
    let margin: UInt64
    let admit: (_ free: UInt64, _ margin: UInt64, _ existing: [StageClaim], _ next: UInt64) throws -> Bool
    var spaceLimit: UInt64?
    var observe: (String) -> Void = { _ in }

    static func identity(_ root: URL) throws -> String {
        guard let id = try root.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString,
              !id.isEmpty else { throw StageError.held }
        return id
    }

    private var ledger: URL { root.appendingPathComponent("staging.json") }

    private func file(_ owner: UUID) -> URL {
        root.appendingPathComponent(owner.uuidString + ".stage")
    }

    private func pendingFile(_ id: UUID) -> URL {
        root.appendingPathComponent(id.uuidString + ".pending")
    }

    private func terminal(_ owner: UUID) -> URL {
        root.appendingPathComponent(owner.uuidString + ".released.json")
    }

    private func locked<T>(_ body: (Int32, UInt64) throws -> T) throws -> T {
        try ensureStage(root.path.utf8.elementsEqual(root.resolvingSymlinksInPath().path.utf8))
        let fd = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        try ensureStage(fd >= 0)
        defer { close(fd) }
        var s = stat()
        try ensureStage(flock(fd, LOCK_EX | LOCK_NB) == 0 && fstat(fd, &s) == 0 &&
                        s.st_uid == geteuid() && s.st_mode & 0o077 == 0)
        try ensureStage(try Self.identity(root) == volume)
        return try body(fd, s.st_ino)
    }

    // Return only after the name has been installed. A later directory
    // sync failure cannot safely roll back the files referenced by this book.
    private func install(_ book: StageLedger, at path: URL, exclusive: Bool = false) throws {
        let bytes = try JSONEncoder().encode(book)
        let temp = root.appendingPathComponent(UUID().uuidString)
        let fd = open(temp.path, O_CREAT | O_WRONLY | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0o600)
        try ensureStage(fd >= 0)
        let out = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        do {
            try out.write(contentsOf: bytes)
            try out.synchronize()
            try out.close()
            try ensureStage(renamex_np(temp.path, path.path, exclusive ? UInt32(RENAME_EXCL) : 0) == 0)
        } catch {
            unlink(temp.path)
            throw error
        }
    }

    private func save(_ book: StageLedger, _ directory: Int32) throws {
        try install(book, at: ledger)
        try ensureStage(fsync(directory) == 0)
    }

    func provision() throws {
        try locked { fd, inode in
            try ensureStage(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
            try save(StageLedger(format: 1, volume: volume, directory: inode,
                                 margin: margin, copies: []), fd)
        }
    }

    private func privateFile(_ s: stat) throws {
        try ensureStage(s.st_uid == geteuid() && s.st_nlink == 1 && s.st_mode & S_IFMT == S_IFREG &&
                        s.st_mode & 0o077 == 0 && s.st_size >= 0 && s.st_blocks >= 0)
    }

    private func load(_ inode: UInt64) throws -> StageLedger {
        guard let book = try read(ledger, inode) else { throw StageError.held }
        return book
    }

    private func read(_ path: URL, _ inode: UInt64) throws -> StageLedger? {
        let fd = open(path.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        if fd < 0 && errno == ENOENT { return nil }
        try ensureStage(fd >= 0)
        let input = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? input.close() }
        var s = stat()
        try ensureStage(fstat(fd, &s) == 0)
        try privateFile(s)
        let book = try JSONDecoder().decode(StageLedger.self, from: input.readToEnd() ?? Data())
        try ensureStage(book.format == 1 && book.volume == volume && book.directory == inode &&
                        book.margin == margin)
        var owners = Set<UUID>(), operations = Set<UUID>()
        for row in book.copies {
            try ensureStage(owners.insert(row.plan.owner).inserted && row.operations.count == row.plan.destinations.count &&
                            row.receipts.count == row.operations.count && (row.size == nil) == (row.sha == nil) &&
                            (row.pending == nil || row.size == nil) &&
                            (!row.releasing || row.complete) && (!row.released || row.releasing))
            for op in row.operations { try ensureStage(operations.insert(op).inserted) }
            try ensureStage(try row.plan.ceiling() == row.ceiling)
            if let size = row.size {
                try ensureStage(size <= row.ceiling && row.sha?.count == 32 &&
                                (row.plan.size == nil || row.plan.size == size))
            } else {
                try ensureStage(row.receipts.allSatisfy { $0 == nil })
            }
        }
        return book
    }

    private func inspect(_ row: StageCopy, at candidate: URL? = nil) throws -> stat {
        var s = stat()
        let path = candidate ?? file(row.plan.owner)
        try ensureStage(lstat(path.path, &s) == 0)
        try privateFile(s)
        try ensureStage(s.st_ino == row.inode && String(describing: s.st_birthtimespec) == row.birth &&
                        s.st_size <= row.ceiling && (row.size == nil || row.size == UInt64(s.st_size)))
        try ensureStage(try Self.identity(path) == volume)
        return s
    }

    private func capacity(_ book: StageLedger, next: UInt64 = 0) throws {
        var claims = [StageClaim]()
        for row in book.copies where !row.released {
            if row.pending != nil {
                claims.append(StageClaim(reserved: row.ceiling, allocated: 0))
                continue
            }
            let s = try inspect(row)
            let allocated = UInt64(s.st_blocks).multipliedReportingOverflow(by: 512)
            try ensureStage(!allocated.overflow)
            claims.append(StageClaim(reserved: row.size ?? row.ceiling,
                                     allocated: min(UInt64(s.st_size), allocated.partialValue)))
        }
        let attrs = try FileManager.default.attributesOfFileSystem(forPath: root.path)
        guard let free = attrs[.systemFreeSize] as? NSNumber,
              try admit(min(spaceLimit ?? UInt64.max, free.uint64Value), margin, claims, next)
        else { throw StageError.space }
    }

    private func openCopy(_ row: StageCopy, write: Bool) throws -> FileHandle {
        let s = try inspect(row)
        let fd = open(file(row.plan.owner).path, (write ? O_WRONLY : O_RDONLY) | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        try ensureStage(fd >= 0)
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var actual = stat()
        try ensureStage(fstat(fd, &actual) == 0 && actual.st_dev == s.st_dev && actual.st_ino == s.st_ino)
        return handle
    }

    private func digest(_ row: StageCopy) throws -> Data {
        let handle = try openCopy(row, write: false)
        defer { try? handle.close() }
        let before = try inspect(row)
        var hash = SHA256()
        var count = 0
        while let data = try handle.read(upToCount: 1 << 20), !data.isEmpty {
            hash.update(data: data)
            count += data.count
        }
        let after = try inspect(row)
        try ensureStage(count == after.st_size && before.st_ctimespec.tv_sec == after.st_ctimespec.tv_sec &&
                        before.st_ctimespec.tv_nsec == after.st_ctimespec.tv_nsec)
        return Data(hash.finalize())
    }

    private func finishReservation(_ index: Int, _ book: inout StageLedger, _ directory: Int32) throws {
        let row = book.copies[index]
        guard let id = row.pending else { return }
        let target = file(row.plan.owner)
        var s = stat()
        if lstat(target.path, &s) != 0 {
            try ensureStage(errno == ENOENT)
            let candidate = pendingFile(id)
            try ensureStage(try inspect(row, at: candidate).st_size == 0)
            try ensureStage(renamex_np(candidate.path, target.path, UInt32(RENAME_EXCL)) == 0)
            observe("installed")
        }
        try ensureStage(try inspect(row).st_size == 0 && fsync(directory) == 0)
        book.copies[index].pending = nil
        try save(book, directory)
        observe("reserved")
    }

    private func reserve(_ adapter: StageAdapter, _ book: inout StageLedger, _ directory: Int32) throws -> Int {
        let plan = adapter.plan
        let ceiling = try plan.ceiling()
        if let index = book.copies.firstIndex(where: { $0.plan.owner == plan.owner }) {
            try ensureStage(book.copies[index].plan == plan)
            try finishReservation(index, &book, directory)
            return index
        }
        try adapter.checkRead(plan.size)
        for index in plan.destinations.indices { try adapter.checkWrite(index) }
        try capacity(book, next: ceiling)
        var s = stat()
        try ensureStage(lstat(file(plan.owner).path, &s) != 0 && errno == ENOENT)
        // Before the intent is durable a crash can leave an unclaimed empty
        // file. Never adopt or sweep it. A retry chooses a fresh name.
        let id = UUID()
        let candidate = pendingFile(id)
        let fd = open(candidate.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        try ensureStage(fd >= 0)
        defer { close(fd) }
        observe("created")
        try ensureStage(fstat(fd, &s) == 0)
        let row = StageCopy(plan: plan, inode: s.st_ino, birth: String(describing: s.st_birthtimespec),
                            ceiling: ceiling, operations: plan.destinations.map { _ in UUID() },
                            receipts: plan.destinations.map { _ in nil }, pending: id)
        book.copies.append(row)
        do {
            try ensureStage(fsync(fd) == 0 && fsync(directory) == 0)
            try install(book, at: ledger)
        } catch {
            if let current = try? inspect(row, at: candidate), current.st_size == 0 {
                unlink(candidate.path)
            }
            throw error
        }
        try ensureStage(fsync(directory) == 0)
        observe("intent")
        let index = book.copies.count - 1
        try finishReservation(index, &book, directory)
        return index
    }

    private func checkProofs(_ row: StageCopy, _ adapter: StageAdapter) throws {
        for i in row.receipts.indices {
            if let proof = row.receipts[i] {
                guard let size = row.size, !proof.isEmpty else { throw StageError.held }
                try adapter.checkProof(i, row.operations[i], size, proof)
            }
        }
    }

    // The terminal proof is durable before the active entry is removed.
    // A crash between the two leaves both copies and requires exact agreement.
    private func released(_ adapter: StageAdapter, _ book: inout StageLedger, _ directory: Int32) throws -> [Data]? {
        let plan = adapter.plan
        guard let history = try read(terminal(plan.owner), book.directory) else { return nil }
        guard history.copies.count == 1, let row = history.copies.first,
              row.plan == plan, row.released else { throw StageError.held }
        try checkProofs(row, adapter)
        if let i = book.copies.firstIndex(where: { $0.plan.owner == plan.owner }) {
            var active = book.copies[i]
            active.released = true
            try ensureStage(active == row && fsync(directory) == 0)
            book.copies.remove(at: i)
            try save(book, directory)
        }
        return row.receipts.compactMap { $0 }
    }

    func run(_ adapter: StageAdapter) throws -> [Data] {
        try locked { directory, inode in
            var book = try load(inode)
            if let proofs = try released(adapter, &book, directory) { return proofs }
            let i = try reserve(adapter, &book, directory)
            var row = book.copies[i]
            try checkProofs(row, adapter)
            if row.complete { return row.receipts.compactMap { $0 } }
            if row.sha == nil {
                try adapter.checkRead(row.plan.size)
                for index in row.operations.indices { try adapter.checkWrite(index) }
                let out = try openCopy(row, write: true)
                defer { try? out.close() }
                try out.truncate(atOffset: 0)
                try capacity(book)
                try adapter.read(out.fileDescriptor, row.ceiling)
                try out.synchronize()
                try out.close()
                observe("flushed")
                row.size = UInt64(try inspect(row).st_size)
                try ensureStage(row.plan.size == nil || row.plan.size == row.size)
                let sha = try digest(row)
                try adapter.verify(file(row.plan.owner), sha)
                row.sha = sha
                try adapter.checkRead(row.size)
                book.copies[i] = row
                try save(book, directory)
                observe("ready")
            }
            for index in row.operations.indices where row.receipts[index] == nil {
                try capacity(book)
                guard let sha = row.sha, let size = row.size, try digest(row) == sha else { throw StageError.held }
                try adapter.checkRead(row.size)
                try adapter.checkWrite(index)
                let proof = try adapter.publish(index, row.operations[index], file(row.plan.owner), sha)
                try ensureStage(!proof.isEmpty)
                try adapter.checkProof(index, row.operations[index], size, proof)
                observe("published")
                row.receipts[index] = proof
                book.copies[i] = row
                try save(book, directory)
            }
            return row.receipts.compactMap { $0 }
        }
    }

    func cleanup(_ adapter: StageAdapter) throws {
        try locked { directory, inode in
            var book = try load(inode)
            if try released(adapter, &book, directory) != nil { return }
            guard let i = book.copies.firstIndex(where: { $0.plan == adapter.plan }),
                  book.copies[i].complete else { throw StageError.held }
            if book.copies[i].released { return }
            try checkProofs(book.copies[i], adapter)
            let path = file(adapter.plan.owner)
            var s = stat()
            if lstat(path.path, &s) == 0 {
                try ensureStage(try digest(book.copies[i]) == book.copies[i].sha)
                book.copies[i].releasing = true
                try save(book, directory)
                _ = try inspect(book.copies[i])
                try ensureStage(unlink(path.path) == 0)
                observe("unlinked")
            } else {
                try ensureStage(errno == ENOENT && book.copies[i].releasing)
            }
            try ensureStage(fsync(directory) == 0)
            var history = StageLedger(format: book.format, volume: volume, directory: inode,
                                      margin: margin, copies: [book.copies[i]])
            history.copies[0].released = true
            try install(history, at: terminal(adapter.plan.owner), exclusive: true)
            try ensureStage(fsync(directory) == 0)
            observe("archived")
            book.copies.remove(at: i)
            try save(book, directory)
        }
    }
}
