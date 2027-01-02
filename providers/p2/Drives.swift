#if BTE_LOCAL_QUALIFICATION
import Foundation

struct SharePoint: P2Backend {
    let http: LocalHTTP
    var profile: P2Profile { http.profile }
    private var items: String { "/v1.0/drives/\(profile.account)/items/" }

    private struct File: Decodable {
        let id, name, eTag: String
        let size: Int
        struct Facet: Decodable {}
        let file: Facet?
        var item: Item { Item(name: name, id: id, version: eTag, size: size) }
    }

    private struct Page: Decodable {
        let value: [File]
        let next: String?
        enum CodingKeys: String, CodingKey {
            case value
            case next = "@odata.nextLink"
        }
    }

    func children() throws -> [Item] {
        try checkP2(profile.service == .sharepoint)
        let base = items + profile.root + "/children"
        var path = base
        var result = [Item]()
        for _ in 0..<16 {
            let page = try JSONDecoder().decode(Page.self, from: http.request(path, [.list]))
            try checkP2(page.value.allSatisfy { $0.file != nil })
            result += page.value.map(\.item)
            try checkP2(result.count <= 256)
            guard let next = page.next else { return result }
            try checkP2(next.hasPrefix(profile.origin + base + "?"))
            path = String(next.dropFirst(profile.origin.count))
        }
        throw P2Error.held
    }

    func download(_ item: Item) throws -> Data {
        try http.request(items + item.id + "/content", [.read], download: true)
    }

    func create(_ name: String, _ data: Data, _ operation: UUID, beforeSend: () throws -> Void) throws -> Receipt {
        struct Session: Decodable { let uploadUrl: String }
        let rights: Set<Right> = [.list, .read, .create, .verify]
        let body = try JSONEncoder().encode(["item": ["@microsoft.graph.conflictBehavior": "fail", "name": name]])
        let path = items + profile.root + ":/" + name + ":/createUploadSession"
        try beforeSend()
        let reply = try http.request(path, rights, method: "POST", headers: ["Content-Type: application/json"], body: body)
        let url = try JSONDecoder().decode(Session.self, from: reply).uploadUrl
        let prefix = profile.origin + "/upload/"
        try checkP2(url.hasPrefix(prefix) && simpleName(String(url.dropFirst(prefix.count))))
        let range = "Content-Range: bytes 0-\(data.count - 1)/\(data.count)"
        try beforeSend()
        let response = try http.request(String(url.dropFirst(profile.origin.count)), rights, method: "PUT",
                                        headers: [range], body: data, status: 201, authorized: false)
        let file = try JSONDecoder().decode(File.self, from: response)
        try checkP2(file.name == name && file.size == data.count && file.file != nil)
        return Receipt(id: file.id, version: file.eTag)
    }
}

struct BoxStore: P2Backend {
    let http: LocalHTTP
    var profile: P2Profile { http.profile }

    private struct Version: Decodable { let id: String }
    private struct File: Decodable {
        let id, name, type: String
        let size: Int
        let file_version: Version
        var item: Item { Item(name: name, id: id, version: file_version.id, size: size) }
    }
    private struct Page: Decodable {
        let entries: [File]
        let total_count: Int
        let offset: Int?
    }

    func children() throws -> [Item] {
        try checkP2(profile.service == .box)
        let base = "/2.0/folders/\(profile.root)/items?fields=id,type,name,size,file_version&limit=256"
        var items = [Item]()
        var total: Int?
        for _ in 0..<16 {
            let reply = try http.request(base + "&offset=\(items.count)", [.list])
            let page = try JSONDecoder().decode(Page.self, from: reply)
            try checkP2(page.offset == items.count && page.total_count <= 256 &&
                        (total == nil || total == page.total_count) && page.entries.allSatisfy { $0.type == "file" })
            total = page.total_count
            items += page.entries.map(\.item)
            if items.count == total { return items }
            try checkP2(!page.entries.isEmpty && items.count < page.total_count)
        }
        throw P2Error.held
    }

    func download(_ item: Item) throws -> Data {
        try checkP2(simpleName(item.version))
        return try http.request("/2.0/files/\(item.id)/content?version=\(item.version)", [.read], download: true)
    }

    func create(_ name: String, _ data: Data, _ operation: UUID, beforeSend: () throws -> Void) throws -> Receipt {
        let boundary = operation.uuidString
        let attributes = try JSONSerialization.data(withJSONObject: ["name": name, "parent": ["id": profile.root]])
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"attributes\"\r\n\r\n".utf8)
        body.append(attributes)
        body.append(Data("\r\n--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(name)\"\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        try beforeSend()
        let reply = try http.request("/2.0/files/content", [.list, .read, .create, .verify], method: "POST",
                                     headers: ["Content-Type: multipart/form-data; boundary=" + boundary],
                                     body: body, status: 201)
        let page = try JSONDecoder().decode(Page.self, from: reply)
        guard page.total_count == 1, page.entries.count == 1, let file = page.entries.first,
              file.type == "file", file.name == name, file.size == data.count else { throw P2Error.held }
        return Receipt(id: file.id, version: file.file_version.id)
    }
}
#endif
