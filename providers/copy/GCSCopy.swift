import Foundation

private struct Rewrite: Decodable {
    let kind, objectSize, totalBytesRewritten: String
    let done: Bool
    let rewriteToken: String?
    let resource: Object?
}

extension GCS {
    func rewrite(_ from: String, to: String, generation: String) throws -> String {
        let store = try UploadStore(directory)
        let intent = try CopyIntent(profile, from, to, generation)
        try require(try number(generation) > 0)
        func authorize() throws {
            try store.checkpoint()
            _ = try permit(.rewrite, from)
            _ = try permit(.rewrite, to)
        }
        func source() throws -> CopyStamp {
            guard let item = try metadata(from, matching: generation) else { throw TransferError.conflict }
            return CopyStamp(bytes: try Int(number(item.size)), crc: item.crc32c, revision: Data(generation.utf8))
        }
        return try store.exclusive {
            try authorize()
            var job = try CopyJob.load(store, intent, source: source)
            let tags = ["operation": job.operation.uuidString, "sourceGeneration": generation]
            while true {
                try authorize()
                let item = try metadata(to)
                let stamp = try item.map {
                    CopyStamp(bytes: try Int(number($0.size)), crc: $0.crc32c, revision: Data($0.generation.utf8))
                }
                let owned = item?.metadata?["operation"] == tags["operation"] &&
                    item?.metadata?["sourceGeneration"] == generation
                try authorize()
                if try job.reconcile(stamp, owned: owned, store: store, policy: decide) { return "verified" }
                try require(try source() == job.source)
                var query = ["ifSourceGenerationMatch": generation, "ifGenerationMatch": "0"]
                if job.phase == .continuation {
                    guard let last = job.tokens.last, let token = String(data: last, encoding: .utf8),
                          !token.isEmpty else { throw TransferError.held }
                    query["rewriteToken"] = token
                }
                let body = try JSONSerialization.data(withJSONObject: ["metadata": tags], options: .sortedKeys)
                job.phase = .pending
                try job.save(store)
                try authorize()
                let reply = try request(.rewrite, from, query: query, destination: to,
                                        headers: ["Content-Type: application/json"], body: body)
                observe("response")
                try require(reply.status == 200)
                // A received proof must pass every check before metadata can confirm it.
                job.phase = .checking
                try job.save(store)
                let step = try reply.decode(Rewrite.self)
                let size = try number(step.objectSize)
                let progress = try number(step.totalBytesRewritten)
                try require(step.kind == "storage#rewriteResponse" && size == job.source.bytes && progress <= size)
                if step.done {
                    guard let result = step.resource, step.rewriteToken == nil, progress == size
                    else { throw TransferError.held }
                    try result.check(profile, to)
                    try require(result.size == step.objectSize && result.crc32c == job.source.crc &&
                                result.metadata?["operation"] == tags["operation"] &&
                                result.metadata?["sourceGeneration"] == generation)
                    job.result = Data(result.generation.utf8)
                    job.phase = .pending
                } else {
                    guard let token = step.rewriteToken, !token.isEmpty, token.utf8.count <= 8192,
                          step.resource == nil, progress > job.progress, progress < size,
                          !job.tokens.contains(Data(token.utf8)) else { throw TransferError.held }
                    job.tokens.append(Data(token.utf8))
                    job.progress = Int(progress)
                    job.phase = .continuation
                }
                try job.save(store)
                observe("checkpoint")
            }
        }
    }
}
