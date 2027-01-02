import Foundation
import CryptoKit

struct Source: Codable, Equatable {
    let revision: String
    let digest: Digest

    static func identify(_ url: URL) throws -> String {
        var s = stat()
        try require(lstat(url.path, &s) == 0 && s.st_mode & S_IFMT == S_IFREG && s.st_size >= 0)
        return "\(s.st_dev):\(s.st_ino):\(s.st_size):\(s.st_mtimespec):\(s.st_ctimespec)"
    }

    init(_ url: URL) throws {
        revision = try Self.identify(url)
        digest = try Digest(url)
        try check(url)
    }

    func check(_ url: URL) throws { try require(try Self.identify(url) == revision) }
}

struct Upload: Codable {
    enum Phase: String, Codable { case creating, active, finalizing, visible, conflict, done }
    var format = 1
    let profile: Profile
    let key: String
    let source: Source
    var operation = UUID().uuidString
    var ifGenerationMatch = "0"
    var phase = Phase.creating
    var sessionHash: Data?
    var durable = 0
    var attempted = 0
    var receipt: Object?
    var result: String?
    var verifiedAt: Date?

    var size: Int { source.digest.bytes }

    func validate(_ profile: Profile, _ key: String) throws {
        try require(format == 1 && self.profile == profile && exact(self.key, key) &&
                    UUID(uuidString: operation)?.uuidString == operation && ifGenerationMatch == "0")
        try checksum(source.digest.crc)
        try require(Data(base64Encoded: source.digest.sha)?.count == 32 && !source.revision.isEmpty)
        try require(durable >= 0 && durable <= attempted && attempted <= size &&
                    attempted - durable <= GCS.block && (durable < size || size == 0))
        try require((phase == .done) == (result != nil) && (phase == .done) == (verifiedAt != nil))
        switch phase {
        case .creating, .conflict: break
        case .active: try require(receipt == nil && (attempted < size || size == 0))
        case .finalizing: try require(receipt == nil && attempted == size)
        case .visible, .done:
            guard let receipt else { throw TransferError.held }
            try require(attempted == size && receipt.metadata?["bteOperation"] == operation)
            try receipt.check(profile, key)
        }
    }

    func save(_ store: UploadStore) throws {
        try store.save(JSONEncoder().encode(self), as: "upload.json")
    }

    mutating func recordSession(_ url: String, _ store: UploadStore) throws {
        try profile.checkSession(url)
        let secret = Data(url.utf8)
        try store.save(secret, as: "session")
        sessionHash = Data(SHA256.hash(data: secret))
        phase = .active
        try save(store)
    }

    func session(_ store: UploadStore) throws -> String {
        guard let secret = try store.read("session"), let url = String(data: secret, encoding: .utf8),
              Data(SHA256.hash(data: secret)) == sessionHash else { throw TransferError.held }
        try profile.checkSession(url)
        return url
    }
}
