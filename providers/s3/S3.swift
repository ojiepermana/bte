import Foundation
import CryptoKit

enum S3Error: Error { case held, conflict, denied, isolated, cancelled, paused }

func require(_ valid: Bool) throws {
    if !valid { throw S3Error.held }
}

func digest(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

func encoded(_ value: String) -> String {
    value.utf8.map { byte in
        switch byte {
        case 48...57, 65...90, 97...122, 45, 46, 95, 126: return String(UnicodeScalar(byte))
        default: return String(format: "%%%02X", byte)
        }
    }.joined()
}

extension XMLElement {
    func children(_ name: String) -> [XMLElement] {
        (children ?? []).compactMap { $0 as? XMLElement }.filter { $0.localName == name }
    }

    func value(_ name: String) throws -> String {
        let nodes = children(name)
        guard nodes.count == 1, let text = nodes.first?.stringValue, !text.isEmpty
        else { throw S3Error.held }
        return text
    }

    func truncated() throws -> Bool {
        let flag = try value("IsTruncated")
        try require(flag == "true" || flag == "false")
        return flag == "true"
    }
}

struct Reply {
    let status: Int
    let headers: [String: String]
    let body: Data

    func xml(_ name: String) throws -> XMLElement {
        guard let text = String(data: body, encoding: .utf8), !text.contains("<!DOCTYPE"),
              !body.contains(0) else { throw S3Error.held }
        let parser = XMLParser(data: body)
        parser.shouldResolveExternalEntities = false
        try require(parser.parse() && parser.parserError == nil)
        let document = try XMLDocument(data: body, options: .nodeLoadExternalEntitiesNever)
        guard let root = document.rootElement(), root.localName == name,
              root.children("Error").isEmpty else { throw S3Error.held }
        return root
    }

    func ok() throws -> Reply {
        if status == 403 { throw S3Error.denied }
        if status == 412 { throw S3Error.conflict }
        try require(status == 200)
        return self
    }
}

struct Profile: Codable, Equatable {
    let account, revision, origin, region, bucket: String
    let observed, expires: TimeInterval  // UTC seconds since the Unix epoch.
    let virtual, versioned, conditional, partSHA256, emptyPart: Bool
    let minimum, maximum, count: Int
    let prefix: String
}

struct Grant {
    let checked, expires: Date
    let list, read, write, resume, readBack: Bool
    let access, secret: String
    let token: String?
    var copyProfile: Profile? = nil
}

struct ObjectStamp: Equatable {
    let size: Int
    let tag: String
    let version, operation, revision: String?

    init(_ reply: Reply, versioned: Bool) throws {
        let h = try reply.ok().headers
        guard let n = Int(h["content-length"] ?? ""), n >= 0,
              let etag = h["etag"], !etag.isEmpty else { throw S3Error.held }
        size = n
        tag = etag
        version = h["x-amz-version-id"]
        if versioned { try require(version != nil && version != "null" && version != "") }
        operation = h["x-amz-meta-operation"]
        revision = h["x-amz-meta-revision"]
    }
}

struct S3 {
    let profile: Profile
    let directory: URL
    let borrowGrant: () throws -> Grant
    var clock: () -> Date = Date.init
    var observe: (String) -> Void = { _ in }

    func credentials() throws -> Grant {
        let grant = try borrowGrant()
        let now = clock()
        guard profile.observed <= now.timeIntervalSince1970, now.timeIntervalSince1970 < profile.expires,
              grant.checked <= now, now < grant.expires, !grant.access.isEmpty, !grant.secret.isEmpty
        else { throw S3Error.denied }
        return grant
    }

    func request(_ method: String, _ key: String = "", query: [String: String] = [:],
                 fields: [String: String] = [:], data: Data = Data(),
                 to file: URL? = nil, limit: Int = 4 << 20) throws -> Reply {
        let p = profile
        let g = try credentials()
        guard !p.account.isEmpty, !p.revision.isEmpty, !p.prefix.isEmpty,
              let origin = URLComponents(string: p.origin), let host = origin.host,
              !host.isEmpty, origin.user == nil, origin.password == nil, origin.path.isEmpty,
              origin.query == nil, origin.fragment == nil,
              origin.scheme == "https" || (origin.scheme == "http" && host == "127.0.0.1" && !p.virtual),
              p.bucket.range(of: #"^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$"#, options: .regularExpression) != nil,
              p.region.range(of: #"^[a-z0-9-]+$"#, options: .regularExpression) != nil
        else { throw S3Error.denied }
        #if !S3_QUALIFICATION
        guard origin.scheme == "http", host == "127.0.0.1", !p.virtual else { throw S3Error.denied }
        #endif
        if key.isEmpty {
            guard g.list, query["prefix"]?.utf8.starts(with: p.prefix.utf8) == true else { throw S3Error.denied }
        } else {
            try require(key.utf8.starts(with: p.prefix.utf8))
            if method == "GET" && query["uploadId"] != nil {
                guard g.resume else { throw S3Error.denied }
            } else if method == "GET" || method == "HEAD" {
                guard g.read else { throw S3Error.denied }
            } else {
                guard g.write, p.conditional, method == "POST" || method == "PUT" else { throw S3Error.denied }
            }
        }
        try require(!p.bucket.contains("..") && !p.bucket.contains(".-") && !p.bucket.contains("-."))
        var base = origin
        if p.virtual { base.host = p.bucket + "." + host }
        guard let address = base.string else { throw S3Error.held }
        // SigV4 in system libcurl requires path normalization. Reject keys it would change.
        let segments = key.components(separatedBy: "/")
        try require(!segments.contains(".") && !segments.contains(".."))
        let path = segments.map(encoded).joined(separator: "/")
        let params = query.keys.sorted().map { encoded($0) + "=" + encoded(query[$0]!) }.joined(separator: "&")
        let url = address + "/" + (p.virtual ? "" : p.bucket + "/") + path + (params.isEmpty ? "" : "?" + params)
        var h = fields
        h["x-amz-content-sha256"] = digest(data)
        h["x-amz-security-token"] = g.token
        try require(h.values.allSatisfy { value in value.utf8.allSatisfy { (32...126).contains($0) } })
        let headers = h.map { $0.key + ": " + $0.value }.joined(separator: "\n")
        let out = file ?? directory.appendingPathComponent(UUID().uuidString)
        let fd = open(out.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        try require(fd >= 0)
        defer {
            close(fd)
            if file == nil { unlink(out.path) }
        }
        var raw = [CChar](repeating: 0, count: 65536)
        let status = data.withUnsafeBytes {
            s3_request(url, p.region, g.access, g.secret, method, headers,
                       $0.baseAddress, data.count, fd, limit, &raw, 65536)
        }
        try require(status > 0)
        var response = [String: String]()
        for line in String(cString: raw).components(separatedBy: "\r\n") {
            if line.hasPrefix("HTTP/") { response.removeAll() }
            if let colon = line.firstIndex(of: ":") {
                let name = line[..<colon].lowercased()
                if ["etag", "content-length", "x-amz-version-id", "x-amz-meta-operation",
                    "x-amz-meta-revision", "x-amz-checksum-sha256", "x-amz-checksum-crc32c", "x-amz-checksum-type"].contains(name) {
                    try require(response[name] == nil)
                }
                response[name] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            }
        }
        return Reply(status: status, headers: response, body: file == nil ? try Data(contentsOf: out) : Data())
    }

    func list(visit: (String) throws -> Void) throws {
        var query = ["list-type": "2", "prefix": profile.prefix]
        var seen = Set<String>()
        while true {
            let root = try request("GET", query: query).ok().xml("ListBucketResult")
            for item in root.children("Contents") {
                let key = try item.value("Key")
                try require(key.utf8.starts(with: profile.prefix.utf8))
                try visit(key)
            }
            if try !root.truncated() { return }
            let token = try root.value("NextContinuationToken")
            try require(seen.insert(token).inserted)
            query["continuation-token"] = token
        }
    }

    func stamp(_ key: String) throws -> ObjectStamp? {
        let reply = try request("HEAD", key)
        if reply.status == 404 && reply.headers["x-amz-delete-marker"] == nil { return nil }
        return try ObjectStamp(reply, versioned: profile.versioned)
    }

    func read(_ key: String, stamp expected: ObjectStamp, into url: URL) throws {
        var query = [String: String]()
        query["versionId"] = expected.version
        let reply = try request("GET", key, query: query, fields: ["If-Match": expected.tag],
                                to: url, limit: expected.size)
        try require(try ObjectStamp(reply, versioned: profile.versioned) == expected)
        try require(try stamp(key) == expected)
    }

    func download(_ key: String, to target: URL) throws {
        guard let current = try stamp(key) else { throw S3Error.held }
        let temporary = directory.appendingPathComponent(UUID().uuidString)
        defer { unlink(temporary.path) }
        try read(key, stamp: current, into: temporary)
        guard link(temporary.path, target.path) == 0 else { throw S3Error.conflict }
    }
}
