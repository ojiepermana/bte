import Foundation
import CryptoKit

enum TransferError: Error { case held, denied, conflict, isolated, paused, cancelled }

func require(_ condition: Bool) throws {
    if !condition { throw TransferError.held }
}

func exact(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }

func encoded(_ value: String) -> String {
    value.utf8.map { byte in
        switch byte {
        case 48...57, 65...90, 97...122, 45, 46, 95, 126: return String(UnicodeScalar(byte))
        default: return String(format: "%%%02X", byte)
        }
    }.joined()
}

func number(_ value: String) throws -> UInt64 {
    guard let n = UInt64(value), String(n) == value else { throw TransferError.held }
    return n
}

func checksum(_ value: String) throws {
    guard let bytes = Data(base64Encoded: value), bytes.count == 4,
          bytes.base64EncodedString() == value else { throw TransferError.held }
}

struct Digest: Codable, Equatable {
    let sha, crc: String
    let bytes: Int

    init(_ url: URL) throws {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        try require(fd >= 0)
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var hash = SHA256()
        var count = 0
        var state: UInt32 = 0
        while let data = try file.read(upToCount: 1 << 20), !data.isEmpty {
            hash.update(data: data)
            state = data.withUnsafeBytes { gcs_crc32c(state, $0.baseAddress, data.count) }
            count += data.count
        }
        sha = Data(hash.finalize()).base64EncodedString()
        crc = withUnsafeBytes(of: state.bigEndian) { Data($0).base64EncodedString() }
        bytes = count
    }
}

struct Profile: Codable, Equatable {
    let account, revision, origin, bucket, prefix: String

    static func == (a: Profile, b: Profile) -> Bool {
        exact(a.account, b.account) && exact(a.revision, b.revision) &&
        exact(a.origin, b.origin) && exact(a.bucket, b.bucket) && exact(a.prefix, b.prefix)
    }

    func check() throws {
        guard !account.isEmpty, !revision.isEmpty, !prefix.isEmpty,
              bucket.range(of: #"^[a-z0-9][a-z0-9._-]{1,61}[a-z0-9]\z"#, options: .regularExpression) != nil,
              !bucket.contains("..") else { throw TransferError.denied }
        #if GCS_QUALIFICATION
        guard exact(origin, "https://storage.googleapis.com") else { throw TransferError.denied }
        #else
        guard let port = UInt16(origin.split(separator: ":").last ?? ""), port > 0,
              exact(origin, "http://127.0.0.1:\(port)") else { throw TransferError.denied }
        #endif
    }

    var objects: String { "/storage/v1/b/" + bucket + "/o" }
    var upload: String { origin + "/upload" + objects }

    func checkSession(_ url: String) throws {
        guard url.utf8.starts(with: (upload + "?").utf8),
              url.utf8.allSatisfy({ (33...126).contains($0) }), !url.contains("#"),
              let parts = URLComponents(string: url), let params = parts.queryItems
        else { throw TransferError.denied }
        let ids = params.filter { $0.name == "upload_id" }
        try require(ids.count == 1 && ids[0].value?.isEmpty == false)
    }
}

// The host supplies a fresh grant for this exact route, separately from the job.
struct Grant: Decodable {
    let profile: Profile
    let checked, expires: TimeInterval
    let list, read, write, resume, patch: Bool
    let rewrite: Bool?
}

enum Access { case list, read, write, resume, patch, rewrite }

struct Reply {
    let status: Int
    let headers: [String: String]
    let body: Data

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        guard let json = try JSONSerialization.jsonObject(with: body) as? [String: Any],
              json["error"] == nil else { throw TransferError.held }
        return try JSONDecoder().decode(type, from: body)
    }
}

struct GCS {
    let profile: Profile
    let directory: URL
    let borrow: () throws -> (Grant, String)
    let decide: ([String]) throws -> String
    var observe: (String) -> Void = { _ in }

    func permit(_ access: Access, _ name: String) throws -> String {
        try profile.check()
        let (grant, token) = try borrow()
        let now = Date().timeIntervalSince1970
        guard name.utf8.starts(with: profile.prefix.utf8), name.utf8.count <= 1024,
              !name.utf8.contains(10), !name.utf8.contains(13),
              grant.profile == profile, grant.checked <= now, now < grant.expires,
              grant.expires - grant.checked <= 3600,
              !token.isEmpty, token.utf8.allSatisfy({ (33...126).contains($0) })
        else { throw TransferError.denied }
        let allowed: Bool
        switch access {
        case .list: allowed = grant.list
        case .read: allowed = grant.read
        case .write: allowed = grant.write && grant.resume && grant.read
        case .resume: allowed = grant.write && grant.resume && grant.read
        case .rewrite: allowed = grant.rewrite == true && grant.read && grant.write && grant.resume
        case .patch: allowed = grant.patch && grant.read
        }
        guard allowed else { throw TransferError.denied }
        return token
    }

    func request(_ access: Access, _ name: String, query: [String: String] = [:],
                 session: String? = nil, destination: String? = nil, headers: [String] = [], body: Data = Data(),
                 output: URL? = nil, borrowed: Int32? = nil, limit: Int = 4 << 20) throws -> Reply {
        let url, method: String
        let params = query.sorted { $0.key < $1.key }.map { encoded($0.key) + "=" + encoded($0.value) }
        let suffix = params.isEmpty ? "" : "?" + params.joined(separator: "&")
        let base = profile.origin + profile.objects
        switch access {
        case .list:
            try require(query["prefix"].map { exact($0, profile.prefix) } == true)
            url = base + suffix
            method = "GET"
        case .read, .patch:
            url = base + "/" + encoded(name) + suffix
            method = access == .read ? "GET" : "PATCH"
        case .rewrite:
            guard let destination, !exact(name, destination), query["ifGenerationMatch"] == "0",
                  let generation = query["ifSourceGenerationMatch"], try number(generation) > 0
            else { throw TransferError.denied }
            _ = try permit(.rewrite, destination)
            url = base + "/" + encoded(name) + "/rewriteTo/b/" + profile.bucket + "/o/" + encoded(destination) + suffix
            method = "POST"
        case .write:
            try require(query["ifGenerationMatch"] == "0" && query["uploadType"] == "resumable")
            url = profile.upload + suffix
            method = "POST"
        case .resume:
            guard let session else { throw TransferError.held }
            try profile.checkSession(session)
            url = session
            method = "PUT"
        }
        let token = try permit(access, name)
        try require(headers.allSatisfy { $0.utf8.allSatisfy { (32...126).contains($0) } })
        let fields = (["Authorization: Bearer " + token, "Expect:"] + headers).joined(separator: "\n")
        let path = output ?? directory.appendingPathComponent(UUID().uuidString)
        try require(limit >= 0 && (borrowed == nil || output == nil))
        let fd = borrowed ?? open(path.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        try require(fd >= 0)
        defer {
            if borrowed == nil {
                close(fd)
                if output == nil { unlink(path.path) }
            }
        }
        var raw = [CChar](repeating: 0, count: 65536)
        let status = body.withUnsafeBytes {
            gcs_request(url, method, fields, $0.baseAddress, body.count, fd, limit, &raw, 65536)
        }
        if status == 401 || status == 403 { throw TransferError.denied }
        if status == 409 || status == 412 { throw TransferError.conflict }
        try require(status > 0)
        if output != nil { try require(fsync(fd) == 0) }
        var response = [String: String]()
        for line in String(cString: raw).components(separatedBy: "\r\n") {
            if line.hasPrefix("HTTP/") { response.removeAll() }
            if let colon = line.firstIndex(of: ":") {
                let field = line[..<colon].lowercased()
                if ["range", "location", "x-goog-generation"].contains(field) {
                    try require(response[field] == nil)
                    response[field] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                }
            }
        }
        if access != .write { try require(response["location"] == nil) }
        return Reply(status: status, headers: response, body: output == nil && borrowed == nil ? try Data(contentsOf: path) : Data())
    }

    func assess(_ version: String, _ expected: Int, _ observed: Int, _ matches: Bool) throws -> String {
        let verdict = try decide(["gcs", "crc", version, String(expected), String(observed), matches ? "same" : "other"])
        try require(verdict == "verified" || verdict == "isolated")
        return verdict
    }
}
