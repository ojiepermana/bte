import Foundation
import CryptoKit

private let chunk = 8 << 20

private func hashFile(_ url: URL) throws -> String {
    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    var hash = SHA256()
    while let block = try file.read(upToCount: 1 << 20), !block.isEmpty {
        hash.update(data: block)
    }
    return hash.finalize().map { String(format: "%02x", $0) }.joined()
}

private struct Source: Codable, Equatable {
    let bytes: Int
    let identity, sha: String

    static func identify(_ url: URL) throws -> (Int, String) {
        var s = stat()
        try require(lstat(url.path, &s) == 0 && (s.st_mode & S_IFMT) == S_IFREG && s.st_size >= 0)
        return (Int(s.st_size), "\(s.st_dev):\(s.st_ino):\(s.st_mtimespec):\(s.st_ctimespec)")
    }

    init(_ url: URL) throws {
        (bytes, identity) = try Self.identify(url)
        sha = try hashFile(url)
        try require(try Self.identify(url) == (bytes, identity))
    }

    var count: Int { bytes == 0 ? 1 : (bytes - 1) / chunk + 1 }
}

private struct Part: Codable {
    let number, start, size: Int
    let sha: String
    var tag: String?
    let checksum: String?
}

struct Proof: Codable {
    let operation, key, version, expected: String
    let observed: String?
    let bytes: Int
    let utc: Date
    let result: String
    let method, algorithm, scope: String
}

private struct Journal: Codable {
    enum Phase: String, Codable { case creating, active, intent, visible, conflict, done }
    var format = 1
    let profile: Profile
    let key: String
    let source: Source
    var operation = UUID().uuidString
    var phase = Phase.creating
    var session: String?
    var parts = [Int: Part]()
    var version, tag: String?
    var cancelled = false
    var proof: Proof?

    func terminalProof() throws -> Proof {
        guard let proof, let observed = proof.observed, let version, !version.isEmpty,
              UUID(uuidString: operation) != nil, proof.operation == operation,
              proof.key.utf8.elementsEqual(key.utf8), proof.version.utf8.elementsEqual(version.utf8),
              proof.bytes == source.bytes, source.bytes >= 0, proof.expected == source.sha,
              proof.method == "readBack", proof.algorithm == "SHA256", proof.scope == "full",
              proof.utc.timeIntervalSinceReferenceDate > 0, proof.utc <= Date()
        else { throw S3Error.held }
        let hex = CharacterSet(charactersIn: "0123456789abcdef")
        for hash in [proof.expected, observed] {
            try require(hash.utf8.count == 64 && hash.unicodeScalars.allSatisfy(hex.contains))
        }
        try require(proof.result == (observed == proof.expected ? "verified" : "isolated"))
        return proof
    }

    func save(_ root: URL) throws {
        let destination = root.appendingPathComponent("upload.json")
        let temp = root.appendingPathComponent(UUID().uuidString)
        let fd = open(temp.path, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW, 0o600)
        try require(fd >= 0)
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { unlink(temp.path) }
        try file.write(contentsOf: JSONEncoder().encode(self))
        try file.synchronize()
        try file.close()
        try require(rename(temp.path, destination.path) == 0)
        let dir = open(root.path, O_RDONLY | O_DIRECTORY)
        try require(dir >= 0)
        defer { close(dir) }
        try require(fsync(dir) == 0)
    }
}

func escape(_ value: String) -> String {
    value.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
}

struct Multipart {
    let client: S3
    let pageSize: Int
    // The reference host supplies BTE decisions. No credentials or identifiers cross this boundary.
    let policy: (String, String, Bool, Bool, Bool) throws -> String
    let assess: (Int, String) throws -> String
    let cancelled: () -> Bool

    private var root: URL { client.directory }
    private var profile: Profile { client.profile }

    private func permit(_ job: inout Journal) throws {
        if cancelled() {
            job.cancelled = true
            try job.save(root)
            throw S3Error.denied
        }
        let grant = try client.credentials()
        guard grant.write, grant.resume, grant.list, grant.read, profile.conditional,
              !job.cancelled else { throw S3Error.denied }
    }

    private func create(_ job: inout Journal) throws {
        try permit(&job)
        job.phase = .creating
        try job.save(root)
        var fields = ["x-amz-meta-operation": job.operation, "x-amz-meta-revision": job.source.sha]
        if profile.partSHA256 { fields["x-amz-checksum-algorithm"] = "SHA256" }
        let xml = try client.request("POST", job.key, query: ["uploads": ""], fields: fields)
            .ok().xml("InitiateMultipartUploadResult")
        try require(try xml.value("Key").utf8.elementsEqual(job.key.utf8))
        try require(try xml.value("Bucket") == profile.bucket)
        job.session = try xml.value("UploadId")
        job.phase = .active
        try job.save(root)
    }

    private func vacant(_ key: String) throws {
        guard try client.stamp(key) == nil else { throw S3Error.conflict }
        try client.history(key, expected: nil)
    }

    private func inventory(_ job: Journal) throws -> [Int: String]? {
        guard let session = job.session else { throw S3Error.held }
        var tags = [Int: String]()
        var previous = 0
        while true {
            var query = ["uploadId": session, "max-parts": String(pageSize)]
            if previous > 0 { query["part-number-marker"] = String(previous) }
            let reply = try client.request("GET", job.key, query: query)
            if reply.status == 404 && previous == 0,
               try reply.xml("Error").value("Code") == "NoSuchUpload" { return nil }
            let page = try reply.ok().xml("ListPartsResult")
            try require(try page.value("UploadId") == session)
            try require(try page.value("Key").utf8.elementsEqual(job.key.utf8))
            try require(try page.value("Bucket") == profile.bucket)
            let begin = previous
            for row in page.children("Part") {
                guard let n = Int(try row.value("PartNumber")), n > previous, n <= job.source.count,
                      let part = job.parts[n], part.number == n, part.start == (n - 1) * chunk,
                      part.size == min(chunk, job.source.bytes - part.start),
                      try Int(row.value("Size")) == part.size
                else { throw S3Error.held }
                if profile.partSHA256 { try require(try row.value("ChecksumSHA256") == part.checksum) }
                let tag = try row.value("ETag")
                if let expected = part.tag {
                    try require(tag == expected)
                } else {
                    try require(profile.partSHA256)
                }
                tags[n] = tag
                previous = n
            }
            client.observe("page")
            if try !page.truncated() { break }
            try require(previous > begin)
            try require(try Int(page.value("NextPartNumberMarker")) == previous)
        }
        for (number, part) in job.parts where part.tag != nil {
            try require(tags[number] != nil)
        }
        return tags
    }

    private func transfer(_ job: inout Journal, from url: URL, existing: [Int: String]) throws {
        guard let session = job.session else { throw S3Error.held }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var sha = SHA256()
        for number in 1...job.source.count {
            let start = (number - 1) * chunk
            let size = min(chunk, job.source.bytes - start)
            let data = try file.read(upToCount: size) ?? Data()
            try require(data.count == size)
            sha.update(data: data)
            let hash = digest(data)
            if let tag = existing[number] {
                guard let part = job.parts[number], part.sha == hash else { throw S3Error.held }
                if part.tag == nil {
                    // Bind the listed checksum to the source before saving the recovered ETag.
                    try require(part.checksum == Data(SHA256.hash(data: data)).base64EncodedString())
                    job.parts[number]?.tag = tag
                    try job.save(root)
                }
                continue
            }
            try permit(&job)
            try require(try Source.identify(url) == (job.source.bytes, job.source.identity))
            var headers = [String: String]()
            if profile.partSHA256 { headers["x-amz-checksum-sha256"] = Data(SHA256.hash(data: data)).base64EncodedString() }
            let checksum = headers["x-amz-checksum-sha256"]
            job.parts[number] = Part(number: number, start: start, size: size, sha: hash, checksum: checksum)
            try job.save(root)
            let reply = try client.request("PUT", job.key,
                query: ["partNumber": String(number), "uploadId": session], fields: headers, data: data).ok()
            guard let tag = reply.headers["etag"], !tag.isEmpty,
                  checksum == nil || reply.headers["x-amz-checksum-sha256"] == checksum else { throw S3Error.held }
            client.observe("ack\(number)")
            job.parts[number]?.tag = tag
            try job.save(root)
            client.observe("part\(number)")
        }
        try require(sha.finalize().map { String(format: "%02x", $0) }.joined() == job.source.sha)
    }

    private func complete(_ job: inout Journal, from url: URL) throws {
        guard let session = job.session, job.parts.count == job.source.count,
              try inventory(job)?.count == job.source.count else { throw S3Error.held }
        var xml = "<CompleteMultipartUpload>"
        for n in 1...job.source.count {
            guard let part = job.parts[n], let tag = part.tag else { throw S3Error.held }
            xml += "<Part><PartNumber>\(n)</PartNumber><ETag>\(escape(tag))</ETag>"
            if let checksum = part.checksum { xml += "<ChecksumSHA256>\(checksum)</ChecksumSHA256>" }
            xml += "</Part>"
        }
        xml += "</CompleteMultipartUpload>"
        try vacant(job.key)
        try require(try Source.identify(url) == (job.source.bytes, job.source.identity))
        try permit(&job)
        job.phase = .intent
        try job.save(root)
        client.observe("intent")
        try permit(&job)
        let reply = try client.request("POST", job.key, query: ["uploadId": session],
            fields: ["If-None-Match": "*", "Content-Type": "application/xml"], data: Data(xml.utf8))
        client.observe("response")
        if reply.status == 412 {
            job.phase = .conflict
            try job.save(root)
            throw S3Error.conflict
        }
        let result = try reply.ok().xml("CompleteMultipartUploadResult")
        try require(try result.value("Key").utf8.elementsEqual(job.key.utf8))
        try require(try result.value("Bucket") == profile.bucket)
        job.tag = try result.value("ETag")
        job.version = reply.headers["x-amz-version-id"]
        if profile.versioned { try require(job.version != nil) }
        job.phase = .visible
        try job.save(root)
    }

    private func verify(_ job: inout Journal) throws -> Proof {
        guard let stamp = try client.stamp(job.key) else { throw S3Error.held }
        guard stamp.operation == job.operation, stamp.revision == job.source.sha,
              stamp.size == job.source.bytes, let version = stamp.version,
              job.version == nil || version == job.version, job.tag == nil || job.tag == stamp.tag
        else { throw S3Error.conflict }
        try client.history(job.key, expected: version)
        var observed: String?
        if try client.credentials().readBack {
            let temp = root.appendingPathComponent(UUID().uuidString)
            defer { unlink(temp.path) }
            try client.read(job.key, stamp: stamp, into: temp)
            observed = try hashFile(temp)
        } else if job.phase != .visible { throw S3Error.held }
        let comparison = observed.map { $0 == job.source.sha ? "equal" : "different" } ?? "unknown"
        let result = try assess(stamp.size, comparison)
        if result == "verified" {
            try require(try policy("same", "unknown", false, true, false) == "adopt")
        } else { try require(result == "isolated" || result == "unverified") }
        let proof = Proof(operation: job.operation, key: job.key, version: version, expected: job.source.sha,
                          observed: observed, bytes: stamp.size, utc: Date(), result: result,
                          method: observed == nil ? "size" : "readBack",
                          algorithm: "SHA256", scope: "full")
        job.proof = proof
        job.version = version
        job.tag = stamp.tag
        if result != "unverified" { job.phase = .done }
        try job.save(root)
        return proof
    }

    func run(source: URL, key: String) throws -> Proof {
        var directory = stat()
        try require(lstat(root.path, &directory) == 0 && directory.st_uid == geteuid()
                    && directory.st_mode & S_IFMT == S_IFDIR && directory.st_mode & 0o077 == 0)
        let lock = open(root.appendingPathComponent("owner").path, O_RDWR | O_CREAT | O_NOFOLLOW, 0o600)
        try require(lock >= 0)
        defer { close(lock) }
        try require(flock(lock, LOCK_EX | LOCK_NB) == 0)
        let path = root.appendingPathComponent("upload.json")
        var job: Journal
        if FileManager.default.fileExists(atPath: path.path) {
            job = try JSONDecoder().decode(Journal.self, from: Data(contentsOf: path))
            try require(job.format == 1 && job.profile == profile && job.key.utf8.elementsEqual(key.utf8))
            if job.phase == .done { return try job.terminalProof() }
            if cancelled() { job.cancelled = true; try job.save(root) }
            switch job.phase {
            case .intent, .visible: return try verify(&job)
            case .conflict: throw S3Error.conflict
            case .creating, .done: throw S3Error.held
            case .active: break
            }
            try require(!job.cancelled && job.session?.isEmpty == false)
            try require(try Source(source) == job.source)
        } else {
            job = Journal(profile: profile, key: key, source: try Source(source))
        }
        try require(job.parts.keys.allSatisfy { $0 > 0 && $0 <= job.source.count })
        try require(job.source.bytes > 0 || profile.emptyPart)
        try require(profile.minimum > 0 && profile.minimum <= chunk && chunk <= profile.maximum)
        try require(job.source.count <= min(10000, profile.count) && (1...1000).contains(pageSize))
        try permit(&job)
        try vacant(key)
        let existing = job.session == nil ? nil : try inventory(job)
        let step = try policy("absent", existing == nil ? "absent" : "same", true, false, true)
        if step == "replace" {
            try require(existing == nil)
            job = Journal(profile: profile, key: key, source: job.source)
            try create(&job)
        } else { try require(step == "compare" && existing != nil) }
        try transfer(&job, from: source, existing: existing ?? [:])
        try complete(&job, from: source)
        return try verify(&job)
    }
}

extension S3 {
    // A current HEAD alone cannot exclude an earlier effect hidden by a delete marker.
    func history(_ key: String, expected: String?) throws {
        try require(profile.versioned)
        var query = ["versions": "", "prefix": key]
        var seen = Set<[String]>()
        var matches = 0
        while true {
            let xml = try request("GET", query: query).ok().xml("ListVersionsResult")
            for item in xml.children("Version") + xml.children("DeleteMarker") {
                guard try item.value("Key").utf8.elementsEqual(key.utf8) else { continue }
                guard item.localName == "Version", let version = expected,
                      try item.value("VersionId") == version, matches == 0 else { throw S3Error.conflict }
                matches += 1
            }
            if try !xml.truncated() { break }
            let marker = try xml.value("NextKeyMarker")
            let version = try xml.value("NextVersionIdMarker")
            try require(seen.insert([marker, version]).inserted)
            query["key-marker"] = marker
            query["version-id-marker"] = version
        }
        try require(matches == (expected == nil ? 0 : 1))
    }
}
