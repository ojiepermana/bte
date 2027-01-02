import Foundation
import CryptoKit

private func requireVolume(_ ok: Bool) throws {
    if !ok { throw ReservationError.reconcile }
}

private func component(_ name: String) throws {
    try LocalPath.validate(name)
    try requireVolume(!name.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains))
}

private func metadata(_ fd: Int32) throws -> stat {
    var value = stat()
    try requireVolume(fstat(fd, &value) == 0 && value.st_ino != 0)
    return value
}

private func directory(_ path: String) throws -> FileHandle {
    try requireVolume(path.hasPrefix("/") && !path.utf8.contains(0))
    let fd = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
    try requireVolume(fd >= 0)
    return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
}

// The host authenticates the share and rechecks its stable ID on reconnect.
// Never persist a mount URL, which may include credentials.
struct VolumeRoot: Equatable, Codable {
    enum Kind: String, Codable {
        case local, disk, mounted
        #if TEST_IMAGE
        case fixtureImage
        #endif
    }
    let kind: Kind
    let path: String
    let volume: String
    let parent: UInt64

    init(_ path: String, kind: Kind, shareID: String? = nil) throws {
        let dir = try directory(path)
        defer { try? dir.close() }
        var fs = statfs()
        try requireVolume(fstatfs(dir.fileDescriptor, &fs) == 0)
        let local = fs.f_flags & UInt32(MNT_LOCAL) != 0
        try requireVolume(local == (kind != .mounted))
        let url = URL(fileURLWithPath: path)
        if local {
            let keys: Set<URLResourceKey> = [.volumeUUIDStringKey, .volumeIsInternalKey]
            let values = try url.resourceValues(forKeys: keys)
            guard let uuid = values.volumeUUIDString, !uuid.isEmpty else { throw ReservationError.unsafe }
            if kind == .disk { try requireVolume(values.volumeIsInternal == false) }
            volume = uuid
        } else {
            guard let shareID, !shareID.isEmpty else { throw ReservationError.unsafe }
            let source = withUnsafeBytes(of: &fs.f_mntfromname) { Data($0.prefix(while: { $0 != 0 })) }
            try requireVolume(!source.isEmpty)
            volume = opaque(shareID + ":" + source.base64EncodedString())
        }
        self.path = path
        self.kind = kind
        parent = try metadata(dir.fileDescriptor).st_ino
    }

    func check(_ dir: FileHandle, shareID: String?) throws {
        let live = try VolumeRoot(path, kind: kind, shareID: shareID)
        let held = try metadata(dir.fileDescriptor)
        var current = stat()
        try requireVolume(self == live && lstat(path, &current) == 0 &&
                          current.st_dev == held.st_dev && current.st_ino == parent && held.st_ino == parent)
    }

    func list(shareID: String?, allowed: () -> Bool, visit: (String) throws -> Void) throws {
        try requireVolume(allowed())
        let dir = try directory(path)
        defer { try? dir.close() }
        try check(dir, shareID: shareID)
        let fd = dup(dir.fileDescriptor)
        try requireVolume(fd >= 0)
        guard let stream = fdopendir(fd) else {
            close(fd)
            throw ReservationError.unsafe
        }
        defer { closedir(stream) }
        while true {
            errno = 0
            guard let entry = readdir(stream) else {
                try requireVolume(errno == 0)
                break
            }
            let name = withUnsafeBytes(of: &entry.pointee.d_name) {
                String(bytes: $0.prefix(while: { $0 != 0 }), encoding: .utf8)
            }
            guard let name else { throw ReservationError.unsafe }
            if name == "." || name == ".." { continue }
            try component(name)
            try requireVolume(allowed())
            try visit(name)
        }
        try check(dir, shareID: shareID)
    }
}

private struct OpenObject {
    let dir: FileHandle
    let file: FileHandle
    let root: VolumeRoot
    let name: String
    let inode: UInt64

    init(_ root: VolumeRoot, _ name: String, share: String?, flags: Int32) throws {
        try component(name)
        self.root = root
        self.name = name
        dir = try directory(root.path)
        try root.check(dir, shareID: share)
        let fd = openat(dir.fileDescriptor, name, flags | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0o600)
        try requireVolume(fd >= 0)
        file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        inode = try metadata(fd).st_ino
        _ = try check(share)
    }

    func check(_ share: String?) throws -> stat {
        try root.check(dir, shareID: share)
        let info = try metadata(file.fileDescriptor)
        let parent = try metadata(dir.fileDescriptor)
        var slot = stat()
        try requireVolume(fstatat(dir.fileDescriptor, name, &slot, AT_SYMLINK_NOFOLLOW) == 0 &&
                          info.st_dev == parent.st_dev && info.st_dev == slot.st_dev &&
                          info.st_ino == inode && slot.st_ino == inode && info.st_nlink == 1 &&
                          info.st_mode & S_IFMT == S_IFREG && info.st_size >= 0)
        return info
    }

    func read(_ count: UInt64, permit: (Int) -> Bool, consume: (Data) throws -> Void) throws -> String {
        try file.seek(toOffset: 0)
        var hash = SHA256()
        var left = count
        while left > 0 {
            let size = Int(min(left, 1 << 20))
            try requireVolume(permit(size))
            guard let data = try file.read(upToCount: size), !data.isEmpty else {
                throw ReservationError.reconcile
            }
            hash.update(data: data)
            try consume(data)
            left -= UInt64(data.count)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

struct VolumeReceipt: Codable, Equatable {
    let job: VolumeTransfer
    let sourceID: UInt64
    let partID: UInt64
    let revision: String
    let bytes: UInt64
    let sha256: String
    var end: UInt64
    var prefix: String
}

// Caller retains the exclusive reservation and a stable tree lease (including
// other NAS writers) until return. Persist checkpoints in the local journal.
// The verified part is still private. Publication is a separate host action.
struct VolumeTransfer: Codable, Equatable {
    enum Access { case read, create, write, resume, verify }
    let owner: UUID
    let generation: UInt64
    let source: VolumeRoot
    let input: String
    let target: VolumeRoot
    let part: String

    func run(saved: VolumeReceipt?, shareID: String?, controlled: Bool,
             permit: (Access, Int) -> Bool,
             checkpoint: (VolumeReceipt) throws -> Void) throws -> VolumeReceipt {
        try requireVolume(controlled && generation != 0 && (source.kind == .local) != (target.kind == .local))
        try requireVolume(permit(.read, 0) && permit(.write, 0) && permit(.verify, 0))
        if let saved {
            try requireVolume(saved.job == self && permit(.resume, 0))
        }
        let src = try OpenObject(source, input, share: shareID, flags: O_RDONLY)
        let original = try src.check(shareID)
        let size = UInt64(original.st_size)
        func revision(_ s: stat) -> String { "\(s.st_size):\(s.st_mtimespec):\(s.st_ctimespec)" }
        func checkSource() throws {
            let current = try src.check(shareID)
            try requireVolume(revision(current) == revision(original))
        }
        let hash = try src.read(size, permit: { permit(.read, $0) }) { _ in }
        try checkSource()
        if let saved {
            try requireVolume(saved.sourceID == src.inode && saved.revision == revision(original) &&
                              saved.bytes == size && saved.sha256 == hash && saved.end <= size)
        } else {
            try requireVolume(permit(.create, 0))
            try checkSource()
        }
        let dst = try OpenObject(target, part, share: shareID,
                                 flags: saved == nil ? O_RDWR | O_CREAT | O_EXCL : O_RDWR)
        let end = saved?.end ?? 0
        let current = try dst.check(shareID)
        try requireVolume(current.st_size == end && (saved == nil || saved?.partID == dst.inode))
        var rolling = SHA256()
        let prefix = try dst.read(end, permit: { permit(.verify, $0) }) { rolling.update(data: $0) }
        if let saved {
            let expected = try src.read(end, permit: { permit(.read, $0) }) { _ in }
            try requireVolume(prefix == expected && prefix == saved.prefix)
        }
        var receipt = VolumeReceipt(job: self, sourceID: src.inode, partID: dst.inode,
                                    revision: revision(original), bytes: size, sha256: hash,
                                    end: end, prefix: prefix)
        func validate() throws {
            try checkSource()
            let state = try dst.check(shareID)
            try requireVolume(state.st_size == receipt.end)
        }
        try validate()
        try checkpoint(receipt)
        try src.file.seek(toOffset: end)
        while receipt.end < size {
            let n = Int(min(size - receipt.end, 1 << 20))
            try requireVolume(permit(.read, n))
            guard let data = try src.file.read(upToCount: n), !data.isEmpty else {
                throw ReservationError.reconcile
            }
            try requireVolume(permit(.write, data.count))
            try validate()
            try dst.file.write(contentsOf: data)
            rolling.update(data: data)
            receipt.end += UInt64(data.count)
            receipt.prefix = rolling.finalize().map { String(format: "%02x", $0) }.joined()
            try validate()
            try dst.file.synchronize()
            try checkpoint(receipt)
        }
        try validate()
        try dst.file.close()
        let result = try OpenObject(target, part, share: shareID, flags: O_RDONLY)
        let before = try result.check(shareID)
        try requireVolume(result.inode == receipt.partID && before.st_size == size)
        let observed = try result.read(size, permit: { permit(.verify, $0) }) { _ in }
        let after = try result.check(shareID)
        try checkSource()
        try requireVolume(revision(before) == revision(after) && observed == hash)
        return receipt
    }
}
