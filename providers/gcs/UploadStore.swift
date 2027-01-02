import Foundation
import CryptoKit

// The host dedicates one owner-only directory to one operation.
struct UploadStore {
    let root: URL

    init(_ root: URL) throws {
        var info = stat()
        try require(lstat(root.path, &info) == 0 && info.st_uid == geteuid() &&
                    info.st_mode & S_IFMT == S_IFDIR && info.st_mode & 0o077 == 0)
        self.root = root
    }

    func exclusive<T>(_ action: () throws -> T) throws -> T {
        let fd = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        try require(fd >= 0)
        defer { close(fd) }
        try require(flock(fd, LOCK_EX | LOCK_NB) == 0)
        return try action()
    }

    func read(_ name: String) throws -> Data? {
        let fd = open(root.appendingPathComponent(name).path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if fd < 0 && errno == ENOENT { return nil }
        try require(fd >= 0)
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var s = stat()
        try require(fstat(fd, &s) == 0 && s.st_uid == geteuid() && s.st_nlink == 1 &&
                    s.st_mode & S_IFMT == S_IFREG && s.st_mode & 0o077 == 0 && s.st_size <= 1 << 20)
        guard let data = try file.readToEnd(), data.count == s.st_size else { throw TransferError.held }
        return data
    }

    private func syncDirectory() throws {
        let dir = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
        try require(dir >= 0)
        defer { close(dir) }
        try require(fsync(dir) == 0)
    }

    func save(_ data: Data, as name: String) throws {
        let temp = root.appendingPathComponent(UUID().uuidString)
        let fd = open(temp.path, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW | O_CLOEXEC, 0o600)
        try require(fd >= 0)
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { unlink(temp.path) }
        try file.write(contentsOf: data)
        try file.synchronize()
        try file.close()
        try require(rename(temp.path, root.appendingPathComponent(name).path) == 0)
        try syncDirectory()
    }

    // Host checkpoints may arrive while the worker owns the journal lock.
    // Cancel and the source retention veto are one irreversible marker.
    func pause() throws { try save(Data("paused".utf8), as: "pause") }
    func cancel() throws { try save(Data("keep".utf8), as: "veto") }

    func resume() throws {
        if try read("veto") != nil { throw TransferError.cancelled }
        try require(unlink(root.appendingPathComponent("pause").path) == 0)
        try syncDirectory()
    }

    func checkpoint() throws {
        if try read("veto") != nil { throw TransferError.cancelled }
        if try read("pause") != nil { throw TransferError.paused }
    }
}

struct Source: Codable, Equatable {
    let revision: String
    let digest: Digest

    static func identify(_ url: URL) throws -> String {
        var s = stat()
        try require(lstat(url.path, &s) == 0 && s.st_mode & S_IFMT == S_IFREG && s.st_size >= 0)
        return "\(s.st_dev):\(s.st_ino):\(s.st_size):\(s.st_mtimespec):\(s.st_ctimespec)"
    }

    init(_ url: URL) throws {
        revision = try Self.identify(url)
        digest = try Digest(url)
        try check(url)
    }

    func check(_ url: URL) throws { try require(try Self.identify(url) == revision) }
}

struct Upload: Codable {
    enum Phase: String, Codable { case creating, active, finalizing, visible, conflict, done }
    var format = 1
    let profile: Profile
    let key: String
    let source: Source
    var operation = UUID().uuidString
    var ifGenerationMatch = "0"
    var phase = Phase.creating
    var sessionHash: Data?
    var durable = 0
    var attempted = 0
    var receipt: Object?
    var result: String?
    var verifiedAt: Date?

    var size: Int { source.digest.bytes }

    func validate(_ profile: Profile, _ key: String) throws {
        try require(format == 1 && self.profile == profile && exact(self.key, key) &&
                    UUID(uuidString: operation)?.uuidString == operation && ifGenerationMatch == "0")
        try checksum(source.digest.crc)
        try require(Data(base64Encoded: source.digest.sha)?.count == 32 && !source.revision.isEmpty)
        try require(durable >= 0 && durable <= attempted && attempted <= size &&
                    attempted - durable <= GCS.block && (durable < size || size == 0))
        try require((phase == .done) == (result != nil) && (phase == .done) == (verifiedAt != nil))
        switch phase {
        case .creating, .conflict: break
        case .active: try require(receipt == nil && (attempted < size || size == 0))
        case .finalizing: try require(receipt == nil && attempted == size)
        case .visible, .done:
            guard let receipt else { throw TransferError.held }
            try require(attempted == size && receipt.metadata?["bteOperation"] == operation)
            try receipt.check(profile, key)
        }
    }

    func save(_ store: UploadStore) throws {
        try store.save(JSONEncoder().encode(self), as: "upload.json")
    }

    mutating func recordSession(_ url: String, _ store: UploadStore) throws {
        try profile.checkSession(url)
        let secret = Data(url.utf8)
        try store.save(secret, as: "session")
        sessionHash = Data(SHA256.hash(data: secret))
        phase = .active
        try save(store)
    }

    func session(_ store: UploadStore) throws -> String {
        guard let secret = try store.read("session"), let url = String(data: secret, encoding: .utf8),
              Data(SHA256.hash(data: secret)) == sessionHash else { throw TransferError.held }
        try profile.checkSession(url)
        return url
    }
}
