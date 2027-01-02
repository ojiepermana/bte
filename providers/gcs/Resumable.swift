import Foundation

extension GCS {
    static let block = 8 << 20

    private func vacant(_ key: String) throws {
        guard try metadata(key) == nil else { throw TransferError.conflict }
    }

    private func start(_ job: inout Upload, _ store: UploadStore) throws {
        try vacant(job.key)
        try job.save(store)
        let body = try JSONEncoder().encode(["metadata": ["bteOperation": job.operation]])
        try store.checkpoint()
        let reply = try request(.write, job.key, query: [
            "uploadType": "resumable", "name": job.key, "ifGenerationMatch": job.ifGenerationMatch
        ], headers: ["Content-Type: application/json", "X-Upload-Content-Type: application/octet-stream",
                     "X-Upload-Content-Length: \(job.size)"], body: body)
        guard reply.status == 200, let url = reply.headers["location"] else { throw TransferError.held }
        try job.recordSession(url, store)
    }

    private func record(_ reply: Reply, sending: Bool, job: inout Upload, store: UploadStore) throws {
        if reply.status == 200 || reply.status == 201 {
            try require(job.phase == .finalizing && reply.headers["range"] == nil)
            job.receipt = try receipt(reply.decode(Object.self), job)
            job.phase = .visible
        } else {
            try require(reply.status == 308)
            var last = "none"
            if let range = reply.headers["range"] {
                try require(range.hasPrefix("bytes=0-"))
                last = String(try number(String(range.dropFirst("bytes=0-".count))))
            }
            let args = ["gcs", sending ? "send" : "status", String(job.durable),
                        String(job.attempted), String(job.size), last]
            guard let next = Int(try decide(args)) else { throw TransferError.held }
            job.durable = next
            job.attempted = next
            job.phase = .active
        }
        try job.save(store)
    }

    private func receipt(_ object: Object, _ job: Upload) throws -> Object {
        try object.check(profile, job.key)
        guard object.metadata?["bteOperation"] == job.operation else { throw TransferError.conflict }
        // Never copy arbitrary remote metadata into the journal.
        return Object(bucket: object.bucket, name: object.name, generation: object.generation,
                      metageneration: object.metageneration, size: object.size, crc32c: object.crc32c,
                      metadata: ["bteOperation": job.operation])
    }

    private func verdict(_ object: Object, _ job: Upload) throws -> String {
        guard let size = Int(object.size) else { throw TransferError.held }
        return try assess(object.generation, job.size, size, object.crc32c == job.source.digest.crc)
    }

    // Reconciliation may finish after a pause or cancellation. It never sends data.
    private func reconcile(_ job: inout Upload, _ store: UploadStore) throws -> String? {
        guard let object = try metadata(job.key, matching: job.receipt?.generation) else {
            try require(job.phase == .finalizing)
            return nil
        }
        let observed = try receipt(object, job)
        if let earlier = job.receipt { try require(earlier.sameContent(observed)) }
        let result = try verdict(observed, job)
        if result == "verified" {
            try require(try decide(["multipart", "same", "unknown", "no", "yes", "no"]) == "adopt")
        }
        job.receipt = observed
        job.result = result
        job.verifiedAt = Date()
        job.phase = .done
        try job.save(store)
        return result
    }

    private func send(_ job: inout Upload, _ store: UploadStore, _ source: URL, _ session: String) throws {
        let fd = open(source.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        try require(fd >= 0)
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        while job.phase == .active {
            try store.checkpoint()
            try file.seek(toOffset: UInt64(job.durable))
            let length = min(Self.block, job.size - job.durable)
            let data = length == 0 ? Data() : try file.read(upToCount: length)
            guard let data, data.count == length else { throw TransferError.held }
            job.attempted = job.durable + length
            var headers = ["Content-Type: application/octet-stream"]
            if job.size > 0 {
                headers.append("Content-Range: bytes \(job.durable)-\(job.attempted - 1)/\(job.size)")
            }
            if job.attempted == job.size {
                try vacant(job.key)
                job.phase = .finalizing
                headers.append("X-Goog-Hash: crc32c=" + job.source.digest.crc)
            }
            try job.save(store)
            observe(job.phase == .finalizing ? "intent" : "block")
            try job.source.check(source)
            try store.checkpoint()
            let reply = try request(.resume, job.key, session: session, headers: headers, body: data)
            observe("ack")
            try record(reply, sending: true, job: &job, store: store)
        }
    }

    private func transfer(_ job: inout Upload, _ store: UploadStore, _ source: URL) throws -> String {
        if job.phase == .conflict { throw TransferError.conflict }
        if job.phase == .done {
            guard let object = job.receipt, let date = job.verifiedAt, date <= Date(),
                  date.timeIntervalSince1970 > 0, let result = job.result,
                  try verdict(object, job) == result else { throw TransferError.held }
            return result
        }
        if job.phase == .visible || job.phase == .finalizing {
            if let result = try reconcile(&job, store) { return result }
        }
        try store.checkpoint()
        let fresh = job.phase == .creating
        if fresh {
            try start(&job, store)
        } else {
            try require(try Source(source) == job.source)
        }
        let session = try job.session(store)
        if !fresh {
            // A missing or expired session is never a reason to create a replacement.
            try store.checkpoint()
            let status = try request(.resume, job.key, session: session,
                                     headers: ["Content-Range: bytes */\(job.size)"])
            try record(status, sending: false, job: &job, store: store)
        }
        try send(&job, store, source, session)
        guard let result = try reconcile(&job, store) else { throw TransferError.held }
        return result
    }

    func upload(_ key: String, from source: URL, operation: UUID? = nil, sha: Data? = nil) throws -> String {
        let store = try UploadStore(directory)
        return try store.exclusive {
            _ = try permit(.write, key)
            var job: Upload
            if let bytes = try store.read("upload.json") {
                job = try JSONDecoder().decode(Upload.self, from: bytes)
                try job.validate(profile, key)
                try require(job.phase != .creating && (operation == nil || operation?.uuidString == job.operation))
            } else {
                try store.checkpoint()
                try require(try store.read("session") == nil)
                job = Upload(profile: profile, key: key, source: try Source(source))
                if let operation { job.operation = operation.uuidString }
            }
            if let sha { try require(job.source.digest.sha == sha.base64EncodedString()) }
            do {
                return try transfer(&job, store, source)
            } catch TransferError.conflict {
                job.phase = .conflict
                try job.save(store)
                throw TransferError.conflict
            }
        }
    }
}
