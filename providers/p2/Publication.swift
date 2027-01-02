#if BTE_LOCAL_QUALIFICATION
import Foundation

// Only our own preflight can prove that no content request was sent.
private struct CancelledBeforeSend: Error {}

private struct Intent: Codable {
    var format = 1
    let profile: P2Profile
    let name, sourceRevision, expected: String
    let bytes: Int
    var operation = UUID()
    var stoppedBeforeSend = false
    var cancelled = false
    var receipt: Receipt?
    var proof: P2Proof?

    func save(_ directory: URL) throws {
        let temp = directory.appendingPathComponent(UUID().uuidString)
        let fd = open(temp.path, O_CREAT | O_EXCL | O_NOFOLLOW | O_WRONLY, 0o600)
        try checkP2(fd >= 0)
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { unlink(temp.path) }
        try file.write(contentsOf: JSONEncoder().encode(self))
        try file.synchronize()
        try file.close()
        try checkP2(rename(temp.path, directory.appendingPathComponent("intent.json").path) == 0)
        let dir = open(directory.path, O_DIRECTORY | O_RDONLY)
        try checkP2(dir >= 0)
        defer { close(dir) }
        try checkP2(fsync(dir) == 0)
    }
}

extension P2Adapter {
    // Each job owns a private directory. The immutable input is bounded before network I/O.
    func publish(_ data: Data, revision: String, name: String, directory: URL,
                 cancelled: () -> Bool, observe: (String) -> Void) throws -> P2Proof {
        try checkP2(simpleName(name) && simpleName(revision) && !data.isEmpty && data.count <= Self.limit)
        let fd = open(directory.appendingPathComponent("writer").path, O_CREAT | O_RDWR | O_NOFOLLOW, 0o600)
        try checkP2(fd >= 0)
        defer { close(fd) }
        try checkP2(flock(fd, LOCK_EX | LOCK_NB) == 0)
        let path = directory.appendingPathComponent("intent.json")
        var job = Intent(profile: access.profile, name: name, sourceRevision: revision,
                         expected: p2Hash(data), bytes: data.count)
        var info = stat()
        if lstat(path.path, &info) == 0 {
            try checkP2(info.st_mode & S_IFMT == S_IFREG && info.st_size <= 16384)
            let saved = try JSONDecoder().decode(Intent.self, from: Data(contentsOf: path))
            try checkP2(saved.format == 1 && saved.profile == job.profile && saved.name == name &&
                        saved.sourceRevision == revision && saved.bytes == data.count && saved.expected == job.expected)
            job = saved
        } else {
            try checkP2(errno == ENOENT)
            if cancelled() {
                job.cancelled = true
                job.stoppedBeforeSend = true
                try job.save(directory)
                throw P2Error.cancelled
            }
            let required: Set<Right> = [.list, .read, .create, .verify]
            try access.require(required)
            guard try !list().contains(where: { $0.name == name }) else { throw P2Error.conflict }
            observe("before")
            try job.save(directory)
            observe("intent")
            do {
                job.receipt = try backend.create(name, data, job.operation) {
                    if cancelled() { throw CancelledBeforeSend() }
                    try access.require(required)
                }
            } catch is CancelledBeforeSend {
                job.stoppedBeforeSend = true
                job.cancelled = true
                try job.save(directory)
                throw P2Error.cancelled
            } catch {
                // A missing reply leaves the effect uncertain even after cancellation.
                if cancelled() {
                    job.cancelled = true
                    try job.save(directory)
                }
                throw error
            }
            if cancelled() { job.cancelled = true }
            try job.save(directory)
            observe("receipt")
        }
        if cancelled() && !job.cancelled {
            job.cancelled = true
            try job.save(directory)
        }
        if job.stoppedBeforeSend {
            try checkP2(job.cancelled && job.receipt == nil && job.proof == nil)
            throw P2Error.cancelled
        }
        if let proof = job.proof {
            try checkP2(simpleName(proof.item.id) && !proof.item.version.isEmpty &&
                        proof.item.name == name && proof.item.id == job.receipt?.id &&
                        proof.item.version == job.receipt?.version && proof.expected == job.expected &&
                        proof.method == "readBack" && proof.scope == "full" && proof.algorithm == "SHA256" &&
                        proof.utc > 0 && proof.utc <= UInt64(Date().timeIntervalSince1970) &&
                        proof.observed.utf8.count == 64 && proof.observed.allSatisfy(\.isHexDigit) &&
                        proof.result == (proof.observed == job.expected && proof.item.size == data.count ? "verified" : "isolated"))
            return proof
        }
        let item = try list().first { $0.name == name }
        if item != nil, let store = backend as? SwiftStore, job.receipt == nil {
            guard access.grant().exclusive else { throw P2Error.held }
            job.receipt = try store.receipt(name, job.operation)
            try job.save(directory)
        }
        var witness = "unknown"
        if let receipt = job.receipt, let item {
            witness = item.id == receipt.id && item.version == receipt.version ? "same" : "other"
        }
        let step = try policy(["multipart", witness, "unknown", "no", job.receipt == nil ? "no" : "yes", "no"])
        if step == "conflict" { throw P2Error.conflict }
        guard step == "adopt", let item, witness == "same" else { throw P2Error.held }
        let (_, proof) = try read(item, expected: job.expected, verifying: true)
        job.proof = proof
        if cancelled() { job.cancelled = true }
        try job.save(directory)
        return proof
    }
}
#endif
