import Foundation

struct Object: Codable {
    let bucket, name, generation, metageneration, size, crc32c: String
    let metadata: [String: String]?

    func check(_ profile: Profile, _ key: String) throws {
        try require(exact(bucket, profile.bucket) && exact(name, key) && name.utf8.starts(with: profile.prefix.utf8))
        try require(try number(generation) > 0)
        try require(try number(metageneration) > 0)
        try require(try number(size) <= Int.max)
        try checksum(crc32c)
    }

    func sameContent(_ other: Object) -> Bool {
        generation == other.generation && size == other.size && crc32c == other.crc32c
    }
}

private struct Page: Decodable {
    let kind: String
    let items: [Object]?
    let nextPageToken: String?
}

extension GCS {
    func list(visit: (Object) throws -> Void) throws {
        var query = ["prefix": profile.prefix, "maxResults": "100"]
        var seen = Set<Data>()
        while true {
            let reply = try request(.list, profile.prefix, query: query)
            try require(reply.status == 200)
            let page = try reply.decode(Page.self)
            try require(page.kind == "storage#objects")
            for item in page.items ?? [] {
                try item.check(profile, item.name)
                try visit(item)
            }
            guard let token = page.nextPageToken else { return }
            try require(!token.isEmpty && seen.insert(Data(token.utf8)).inserted)
            query["pageToken"] = token
        }
    }

    func metadata(_ key: String, matching generation: String? = nil) throws -> Object? {
        var query = [String: String]()
        query["ifGenerationMatch"] = generation
        let reply = try request(.read, key, query: query)
        if reply.status == 404 { return nil }
        try require(reply.status == 200)
        let item = try reply.decode(Object.self)
        try item.check(profile, key)
        if let generation, generation != item.generation { throw TransferError.conflict }
        return item
    }

    // The GET before PATCH protects the content comparison. Both server
    // preconditions are still needed when another writer wins after that GET.
    func patch(_ key: String, generation: String, metageneration: String, label: String) throws -> Object {
        _ = try permit(.patch, key)
        try require(try number(generation) > 0)
        try require(try number(metageneration) > 0)
        guard let before = try metadata(key, matching: generation), before.metageneration == metageneration
        else { throw TransferError.conflict }
        let data = try JSONEncoder().encode(["metadata": ["bteLabel": label]])
        let reply = try request(.patch, key, query: ["ifGenerationMatch": generation,
            "ifMetagenerationMatch": metageneration], headers: ["Content-Type: application/json"], body: data)
        try require(reply.status == 200)
        let result = try reply.decode(Object.self)
        try result.check(profile, key)
        try require(try number(result.metageneration) > number(metageneration))
        try require(before.sameContent(result) && result.metadata?["bteLabel"].map { exact($0, label) } == true)
        return result
    }

    func download(_ key: String, generation: String, to target: URL) throws {
        try require(try number(generation) > 0)
        guard let item = try metadata(key, matching: generation), let size = Int(item.size)
        else { throw TransferError.conflict }
        let temp = directory.appendingPathComponent(UUID().uuidString)
        defer { unlink(temp.path) }
        let reply = try request(.read, key, query: ["alt": "media", "ifGenerationMatch": generation],
                                headers: ["Accept-Encoding: gzip"], output: temp, limit: max(size, 4096))
        try require(reply.status == 200 && reply.headers["x-goog-generation"] == generation)
        let digest = try Digest(temp)
        guard try assess(generation, size, digest.bytes, item.crc32c == digest.crc) == "verified"
        else { throw TransferError.isolated }
        guard let after = try metadata(key, matching: generation), item.sameContent(after)
        else { throw TransferError.conflict }
        _ = try permit(.read, key)
        guard link(temp.path, target.path) == 0 else { throw TransferError.conflict }
    }
}
