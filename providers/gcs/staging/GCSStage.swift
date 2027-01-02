import Foundation

struct GCSStageEndpoint {
    let client: GCS
    let key: String

    private func binding(_ parts: [String]) throws -> Data {
        try JSONEncoder().encode(parts)
    }

    private var profile: Profile { client.profile }

    private func objectID() throws -> Data {
        try binding([profile.origin, profile.bucket, key])
    }

    private func route(writer: Bool = false) throws -> Data {
        var fields = [profile.origin, profile.bucket, key, profile.account, profile.revision, profile.prefix]
        if writer {
            let store = try UploadStore(client.directory)
            var s = stat()
            try require(lstat(store.root.path, &s) == 0)
            let volume = try Staging.identity(store.root)
            fields += [volume, String(s.st_ino), String(describing: s.st_birthtimespec)]
        }
        return try binding(fields)
    }

    func stage(owner: UUID, generation: String, crc: String, size: UInt64?, approvedLimit: UInt64?,
               targets: [GCSStageEndpoint]) throws -> StageAdapter {
        try require(try number(generation) > 0)
        try checksum(crc)
        let ids = try targets.map { try $0.objectID() }
        let sourceID = try objectID()
        try require(Set(ids).count == ids.count && !ids.contains(sourceID))
        let plan = StagePlan(owner: owner, source: try route(), revision: try binding([generation, crc]),
                             destinations: try targets.map { try $0.route(writer: true) }, size: size,
                             approvedLimit: approvedLimit)

        func current() throws -> Int {
            guard let object = try client.metadata(key, matching: generation),
                  object.crc32c == crc, let bytes = Int(object.size),
                  size == nil || size == UInt64(bytes), try bytes <= plan.ceiling()
            else { throw TransferError.held }
            return bytes
        }

        return StageAdapter(plan: plan, checkRead: { frozenSize in
            let bytes = try current()
            try require(frozenSize == nil || frozenSize == UInt64(bytes))
        }, checkWrite: { i in
            try require(try targets[i].route(writer: true) == plan.destinations[i])
            _ = try targets[i].client.permit(.write, targets[i].key)
        }, read: { fd, limit in
            let bytes = try current()
            try require(bytes <= limit)
            let response = try client.request(.read, key,
                query: ["alt": "media", "ifGenerationMatch": generation],
                headers: ["Accept-Encoding: gzip"], borrowed: fd, limit: bytes)
            try require(response.status == 200 && response.headers["x-goog-generation"] == generation)
            var info = stat()
            try require(fstat(fd, &info) == 0 && info.st_size == bytes)
            try require(try current() == bytes)
        }, verify: { url, sha in
            let local = try Digest(url)
            let expected = try current()
            guard local.sha == sha.base64EncodedString(),
                  try client.assess(generation, expected, local.bytes, local.crc == crc) == "verified"
            else { throw TransferError.isolated }
        }, publish: { index, operation, url, sha in
            let dest = targets[index]
            let result = try dest.client.upload(dest.key, from: url, operation: operation, sha: sha)
            let store = try UploadStore(dest.client.directory)
            guard result == "verified", let bytes = try store.read("upload.json") else { throw TransferError.held }
            let upload = try JSONDecoder().decode(Upload.self, from: bytes)
            try upload.validate(dest.client.profile, dest.key)
            guard upload.phase == .done, upload.operation == operation.uuidString,
                  upload.result == result, let receipt = upload.receipt,
                  receipt.crc32c == crc, receipt.size == String(upload.source.digest.bytes)
            else { throw TransferError.held }
            return try JSONEncoder().encode(receipt)
        }, checkProof: { index, operation, bytes, proof in
            let receipt = try JSONDecoder().decode(Object.self, from: proof)
            try receipt.check(targets[index].profile, targets[index].key)
            try require(receipt.metadata?["bteOperation"] == operation.uuidString &&
                        receipt.crc32c == crc && receipt.size == String(bytes))
        })
    }
}
