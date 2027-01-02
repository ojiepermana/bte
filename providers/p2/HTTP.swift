#if BTE_LOCAL_QUALIFICATION
import Foundation

// Synthetic grants only. No user curl configuration, proxies, redirects or automatic retries.
struct LocalHTTP {
    let access: P2Access
    var profile: P2Profile { access.profile }

    func request(_ path: String, _ rights: Set<Right>, method: String = "GET",
                 headers: [String] = [], body: Data? = nil, status: Int = 200,
                 authorized: Bool = true, download: Bool = false, emptyListing: Bool = false) throws -> Data {
        try access.require(rights)
        try checkP2(path.hasPrefix("/") && path.utf8.allSatisfy { $0 > 32 && $0 < 127 })
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        process.environment = [:]
        var args = ["-q", "-s", "--globoff", "--noproxy", "*", "--max-time", "8",
                    "--proto", "=http", "-w", download ? "\n%{redirect_url}%{http_code}" : "%{http_code}",
                    "-X", method]
        if method == "HEAD" { args.append("--head") }
        if authorized {
            args += ["-H", profile.service == .swift ? "X-Auth-Token: synthetic" : "Authorization: Bearer synthetic"]
        }
        for header in headers {
            try checkP2(!header.contains("\r") && !header.contains("\n"))
            args += ["-H", header]
        }
        let input = Pipe()
        if body != nil {
            args += ["--data-binary", "@-"]
            process.standardInput = input
        }
        process.arguments = args + [profile.origin + path]
        process.standardOutput = output
        try process.run()
        defer { process.waitUntilExit() }
        if let body {
            defer { try? input.fileHandleForWriting.close() }
            try input.fileHandleForWriting.write(contentsOf: body)
        }
        var response = Data()
        while let block = try output.fileHandleForReading.read(upToCount: 16384), !block.isEmpty {
            response.append(block)
            if response.count > P2Adapter.limit + (download ? 512 : 3) {
                process.terminate()
                throw P2Error.held
            }
        }
        process.waitUntilExit()
        try checkP2(process.terminationStatus == 0)
        let code = Int(String(decoding: response.suffix(3), as: UTF8.self))
        if code == 401 || code == 403 { throw P2Error.denied }
        if code == 409 || code == 412 { throw P2Error.conflict }
        if emptyListing && code == 204 {
            try checkP2(profile.service == .swift && method == "GET" && response.count == 3)
            return Data("[]".utf8)
        }
        if download {
            guard let split = response.dropLast(3).lastIndex(of: 10) else { throw P2Error.held }
            if code == 302 {
                let url = String(decoding: response[(split + 1)...].dropLast(3), as: UTF8.self)
                let prefix = profile.origin + "/download/"
                try checkP2(url.hasPrefix(prefix) && simpleName(String(url.dropFirst(prefix.count))))
                return try request(String(url.dropFirst(profile.origin.count)), rights, authorized: false)
            }
            try checkP2(code == status && split <= P2Adapter.limit)
            return response.prefix(split)
        }
        try checkP2(code == status)
        return response.dropLast(3)
    }
}

struct SwiftStore: P2Backend {
    let http: LocalHTTP
    var profile: P2Profile { http.profile }
    var root: String { "/v1/\(profile.account)/\(profile.root)" }

    private struct Object: Decodable {
        let name, hash, last_modified, content_type: String
        let bytes: Int
    }

    func children() throws -> [Item] {
        try checkP2(profile.service == .swift)
        let data = try http.request(root + "?format=json&limit=257", [.list], emptyListing: true)
        let objects = try JSONDecoder().decode([Object].self, from: data)
        try checkP2(objects.count <= 256)
        return try objects.map {
            try checkP2(simpleName($0.name) && simpleName($0.hash) && !$0.last_modified.isEmpty &&
                        $0.content_type == "application/octet-stream")
            let item = Item(name: $0.name, id: $0.name, version: $0.hash + ":" + $0.last_modified, size: $0.bytes)
            _ = try metadata(item, rights: [.list])
            return item
        }
    }

    // A manifest can have the same media type as a regular file. Bind HEAD
    // to the listed object before exposing a snapshot or trusting a marker.
    private func metadata(_ item: Item, rights: Set<Right>) throws -> [String: String] {
        let hash = String(item.version.prefix { $0 != ":" })
        let response = try http.request(root + "/" + item.name, rights, method: "HEAD",
                                        headers: ["If-Match: " + hash])
        var fields = [String: String]()
        for line in String(decoding: response, as: UTF8.self).components(separatedBy: "\r\n").dropFirst() {
            if line.isEmpty { continue }
            guard let split = line.firstIndex(of: ":") else { throw P2Error.held }
            let key = line[..<split].lowercased()
            try checkP2(fields[key] == nil)
            fields[key] = line[line.index(after: split)...].trimmingCharacters(in: .whitespaces)
        }
        try checkP2(fields["x-object-manifest"] == nil && fields["x-static-large-object"] == nil &&
                    (fields["etag"] == hash || fields["etag"] == "\"" + hash + "\"") &&
                    fields["content-length"] == String(item.size))
        return fields
    }

    func download(_ item: Item) throws -> Data {
        let hash = item.version.prefix { $0 != ":" }
        return try http.request(root + "/" + item.name, [.read], headers: ["If-Match: \(hash)"])
    }

    func create(_ name: String, _ data: Data, _ operation: UUID, beforeSend: () throws -> Void) throws -> Receipt {
        let rights: Set<Right> = [.list, .read, .create, .verify]
        try beforeSend()
        _ = try http.request(root + "/" + name, rights, method: "PUT",
                             headers: ["If-None-Match: *", "X-Object-Meta-Operation: " + operation.uuidString,
                                       "Content-Type: application/octet-stream"], body: data, status: 201)
        return try receipt(name, operation)
    }

    func receipt(_ name: String, _ operation: UUID) throws -> Receipt {
        guard let item = try children().first(where: { $0.name == name }) else { throw P2Error.held }
        let fields = try metadata(item, rights: [.read, .verify])
        try checkP2(fields["x-object-meta-operation"] == operation.uuidString)
        return Receipt(id: item.id, version: item.version)
    }
}
#endif
