import Foundation
#if SERVER_S3
private typealias TransferError = S3Error
#endif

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
