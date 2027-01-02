import Foundation

struct CopyIntent: Codable, Equatable {
    let profile: Data
    let source, destination, revision: Data

    init(_ route: Profile, _ from: String, _ to: String, _ version: String) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        profile = try encoder.encode(route)
        source = Data(from.utf8)
        destination = Data(to.utf8)
        revision = Data(version.utf8)
        try require(source != destination && !revision.isEmpty && revision.count <= 1024)
        for key in [from, to] {
            try require(key.utf8.starts(with: route.prefix.utf8) && key.utf8.count <= 1024)
            try require(!key.utf8.contains(10) && !key.utf8.contains(13))
        }
    }
}

struct CopyStamp: Codable, Equatable {
    let bytes: Int
    let crc: String
    let revision: Data
}

struct CopyJob: Codable {
    enum Phase: String, Codable { case fresh, continuation, pending, checking, published }
    let schema: Int
    let intent: CopyIntent
    let operation: UUID
    let source: CopyStamp
    var phase: Phase = .fresh
    var result: Data?
    var tokens: [Data] = []
    var progress = 0
    var session: String?

    static func load(_ store: UploadStore, _ intent: CopyIntent, source: () throws -> CopyStamp) throws -> Self {
        if let bytes = try store.read("server-copy") {
            let job = try JSONDecoder().decode(Self.self, from: bytes)
            try require(job.schema == 1 && job.intent == intent && job.source.revision == intent.revision)
            try require(job.phase != .published || job.result?.isEmpty == false)
            return job
        }
        let stamp = try source()
        try require(stamp.revision == intent.revision)
        return Self(schema: 1, intent: intent, operation: UUID(), source: stamp)
    }

    func save(_ store: UploadStore) throws {
        let bytes = try JSONEncoder().encode(self)
        try require(bytes.count <= 1 << 20)
        try store.save(bytes, as: "server-copy")
    }

    // Only a bound observation from a metadata request can finish the copy.
    mutating func reconcile(_ target: CopyStamp?, owned: Bool, store: UploadStore,
                            policy: ([String]) throws -> String) throws -> Bool {
        try require(phase != .checking)
        let matches = owned && target?.bytes == source.bytes && target?.crc == source.crc &&
            (result == nil || result == target?.revision)
        let witness = target == nil ? "absent" : (matches ? "same" : "other")
        try store.checkpoint()
        // Both grants were checked by the caller. The persisted pair must still match.
        let compatible = source.revision == intent.revision && intent.source != intent.destination
        let action = try policy(["server-copy", phase.rawValue, witness, "yes", compatible ? "yes" : "no"])
        try store.checkpoint()
        if action == "adopt", matches, let target {
            if phase == .published { return true }
            result = target.revision
            phase = .published
            tokens = []
            session = nil
            try save(store)
            return true
        }
        try require(action == "submit" && target == nil)
        return false
    }
}
