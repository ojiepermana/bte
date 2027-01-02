#if BTE_LOCAL_QUALIFICATION
import Foundation
import CryptoKit

enum P2Error: Error { case denied, held, conflict, isolated, cancelled }

func checkP2(_ ok: Bool) throws {
    if !ok { throw P2Error.held }
}

func p2Hash(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

func simpleName(_ value: String) -> Bool {
    !value.isEmpty && value.count <= 128 && value != "." && value != ".." &&
        value.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) ||
            (97...122).contains($0) || [45, 46, 95].contains($0) }
}

enum Service: String, Codable { case swift, sharepoint, box, mega }
enum Right: String, Hashable { case list, read, create, verify }

struct P2Profile: Codable, Equatable {
    let service: Service
    let origin, account, root, revision: String
}

struct P2Grant {
    let profile: P2Profile
    let checked, expires: Date
    let rights: Set<Right>
    let exclusive: Bool
}

struct Item: Codable, Equatable {
    let name, id, version: String
    let size: Int
}

struct Receipt: Codable {
    let id, version: String
}

protocol P2Backend {
    var profile: P2Profile { get }
    func children() throws -> [Item]
    func download(_ item: Item) throws -> Data
    func create(_ name: String, _ data: Data, _ operation: UUID, beforeSend: () throws -> Void) throws -> Receipt
}

struct P2Access {
    let profile: P2Profile
    let grant: () -> P2Grant

    func require(_ rights: Set<Right>) throws {
        let g = grant()
        let now = Date()
        guard g.profile == profile, g.checked.timeIntervalSince1970 > 0,
              g.checked <= now, now < g.expires, rights.isSubset(of: g.rights),
              !rights.contains(.create) || g.exclusive,
              [profile.account, profile.root, profile.revision].allSatisfy(simpleName),
              let port = UInt16(profile.origin.split(separator: ":").last ?? ""), port > 0,
              profile.origin == "http://127.0.0.1:\(port)" else { throw P2Error.denied }
    }
}

struct P2Adapter {
    static let limit = 256 * 1024
    let backend: P2Backend
    let access: P2Access
    let policy: ([String]) throws -> String

    func list() throws -> [Item] {
        try access.require([.list])
        try checkP2(backend.profile == access.profile)
        let items = try backend.children()
        try checkP2(items.count <= 256 && items.allSatisfy {
            simpleName($0.name) && simpleName($0.id) && !$0.version.isEmpty && $0.version.utf8.count <= 512 && $0.size >= 0
        })
        guard Set(items.map(\.name)).count == items.count,
              Set(items.map(\.id)).count == items.count else { throw P2Error.conflict }
        return items
    }

    func read(_ item: Item, expected: String, verifying: Bool = false) throws -> (Data, P2Proof) {
        let rights: Set<Right> = verifying ? [.read, .verify] : [.read]
        try access.require(rights)
        try checkP2(item.size <= Self.limit && expected.count == 64)
        try checkP2(try list().contains(item))
        try access.require(rights)
        let bytes = try backend.download(item)
        try checkP2(bytes.count <= Self.limit && (try list()).contains(item))
        try access.require(rights)
        let observed = p2Hash(bytes)
        let utc = UInt64(Date().timeIntervalSince1970)
        let equal = observed == expected && bytes.count == item.size
        let verdict = try policy(["integrity", String(bytes.count), String(utc), equal ? "equal" : "different"])
        try checkP2(verdict == (equal ? "verified" : "isolated"))
        let proof = P2Proof(item: item, expected: expected, observed: observed, result: verdict,
                            utc: utc, method: "readBack", algorithm: "SHA256", scope: "full")
        return (equal ? bytes : Data(), proof)
    }
}

struct P2Proof: Codable {
    let item: Item
    let expected, observed, result: String
    let utc: UInt64
    let method, algorithm, scope: String
}
#endif
