#if BTE_LOCAL_QUALIFICATION
import Foundation

// The host owns SDK sessions, decryption and completion callbacks. Only completed
// transfers and a complete children snapshot may cross this boundary.
struct MegaNode: Codable {
    let handle, parent, name, fingerprint: String
    let size: Int
}

protocol MegaSession {
    var profile: P2Profile { get }
    func children(of parent: String) throws -> [MegaNode]
    func download(handle: String, limit: Int) throws -> Data
    func uploadNew(parent: String, name: String, data: Data) throws -> MegaNode
}

struct MegaStore: P2Backend {
    let session: MegaSession
    var profile: P2Profile { session.profile }

    func children() throws -> [Item] {
        try checkP2(profile.service == .mega)
        return try session.children(of: profile.root).map {
            try checkP2($0.parent == profile.root)
            return Item(name: $0.name, id: $0.handle, version: $0.fingerprint, size: $0.size)
        }
    }

    func download(_ item: Item) throws -> Data {
        try session.download(handle: item.id, limit: P2Adapter.limit)
    }

    func create(_ name: String, _ data: Data, _ operation: UUID, beforeSend: () throws -> Void) throws -> Receipt {
        try beforeSend()
        let node = try session.uploadNew(parent: profile.root, name: name, data: data)
        try checkP2(node.parent == profile.root && node.name == name && node.size == data.count)
        return Receipt(id: node.handle, version: node.fingerprint)
    }
}
#endif
