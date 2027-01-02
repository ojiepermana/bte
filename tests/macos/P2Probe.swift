import Foundation

// The loopback server models SDK completions, not the encrypted MEGA wire protocol.
private struct NodeFixture: MegaSession {
    let http: LocalHTTP
    var profile: P2Profile { http.profile }

    func children(of parent: String) throws -> [MegaNode] {
        try JSONDecoder().decode([MegaNode].self, from: http.request("/nodes/" + parent, [.list]))
    }

    func download(handle: String, limit: Int) throws -> Data {
        let data = try http.request("/node/" + handle, [.read])
        try checkP2(data.count <= limit)
        return data
    }

    func uploadNew(parent: String, name: String, data: Data) throws -> MegaNode {
        let reply = try http.request("/nodes/" + parent + "/" + name, [.list, .read, .create, .verify],
                                     method: "POST", body: data, status: 201)
        return try JSONDecoder().decode(MegaNode.self, from: reply)
    }
}

@main
struct P2Probe {
    static func policy(_ arguments: [String]) throws -> String {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            .deletingLastPathComponent().appendingPathComponent("policy")
        process.environment = [:]
        process.arguments = arguments
        process.standardOutput = pipe
        try process.run()
        let result = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        try checkP2(process.terminationStatus == 0)
        return String(decoding: result, as: UTF8.self)
    }

    static func main() {
        do {
            let args = CommandLine.arguments
            let profile = try JSONDecoder().decode(P2Profile.self, from: Data(contentsOf: URL(fileURLWithPath: "profile")))
            let flags = Set(args.dropFirst(2))
            let access = P2Access(profile: profile) {
                var rights: Set<Right> = [.list, .read, .create, .verify]
                for flag in flags {
                    if let right = Right(rawValue: flag) { rights.remove(right) }
                }
                return P2Grant(profile: profile, checked: Date().addingTimeInterval(-60),
                               expires: Date().addingTimeInterval(flags.contains("expired") ? -1 : 600),
                               rights: rights, exclusive: !flags.contains("shared"))
            }
            let http = LocalHTTP(access: access)
            let backend: P2Backend
            switch profile.service {
            case .swift: backend = SwiftStore(http: http)
            case .sharepoint: backend = SharePoint(http: http)
            case .mega: backend = MegaStore(session: NodeFixture(http: http))
            case .box: backend = BoxStore(http: http)
            }
            let adapter = P2Adapter(backend: backend, access: access, policy: policy)
            let source = try Data(contentsOf: URL(fileURLWithPath: "source"))
            if args[1] == "read" {
                guard let item = try adapter.list().first(where: { $0.name == "sample" }) else { throw P2Error.held }
                let (data, proof) = try adapter.read(item, expected: p2Hash(source))
                guard proof.result == "verified" else { throw P2Error.isolated }
                try data.write(to: URL(fileURLWithPath: "copy"), options: .withoutOverwriting)
                print(proof.result)
            } else if args[1] == "publish" {
                let proof = try adapter.publish(source, revision: "r1", name: "result",
                    directory: URL(fileURLWithPath: FileManager.default.currentDirectoryPath),
                    cancelled: { flags.contains("cancel") || FileManager.default.fileExists(atPath: "cancel") },
                    observe: { phase in
                        if flags.contains("stop-" + phase) { kill(getpid(), SIGKILL) }
                    })
                print(proof.result)
            } else {
                print(try adapter.list().count)
            }
        } catch let e as P2Error {
            print(e)
            exit(2)
        } catch {
            print("held")
            exit(2)
        }
    }
}
