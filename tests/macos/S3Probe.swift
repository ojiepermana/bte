import Foundation

@main
struct S3Probe {
    #if BTFS_S3
    // Stable synthetic account slot across worker restarts.
    static let slot = UUID(uuidString: "00000000-0000-4000-8000-000000000022")!
    #endif

    static func decide(_ arguments: [String]) throws -> String {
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
        try require(process.terminationStatus == 0)
        return String(decoding: result, as: UTF8.self)
    }

    @MainActor
    static func main() {
        #if BTFS_S3
        setenv("CFFIXED_USER_HOME", FileManager.default.currentDirectoryPath, 1)
        setenv("HOME", FileManager.default.currentDirectoryPath, 1)
        #endif
        let env = ProcessInfo.processInfo.environment
        do {
            let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            let profile = try JSONDecoder().decode(Profile.self, from: Data(contentsOf: root.appendingPathComponent("profile")))
            let clock: () -> Date
            #if S3_QUALIFICATION
            clock = Date.init
            #else
            if let seconds = env["TEST_NOW"].flatMap(TimeInterval.init) {
                clock = { Date(timeIntervalSince1970: seconds) }
            } else { clock = Date.init }
            #endif
            var revoked = false
            var client = S3(profile: profile, directory: root) {
                // After the final history check, revoke copy between preflight and signing.
                let permitCopy = env["COPY"] == "yes" && !revoked
                if FileManager.default.fileExists(atPath: root.appendingPathComponent("revoke-copy").path) {
                    revoked = true
                }
                return Grant(checked: clock().addingTimeInterval(-1), expires: clock().addingTimeInterval(300),
                      list: true, read: env["DENY"] == nil, write: true, resume: true,
                      readBack: env["WEAK"] == nil, access: env["S3_TEST_ACCESS"] ?? "",
                      secret: env["S3_TEST_SECRET"] ?? "", token: env["S3_TEST_TOKEN"],
                      copyProfile: permitCopy ? profile : nil)
            }
            client.clock = clock
            let command = CommandLine.arguments[1]
            let key = profile.prefix + "sample"
            switch command {
            case "copy":
                let args = CommandLine.arguments
                try require(args.count == 5)
                client.observe = { step in
                    if env["STOP"] == step { kill(getpid(), SIGKILL) }
                }
                print(try client.copyPart(args[2], to: args[3], version: args[4], policy: decide))
            #if BTFS_S3
            case "listOnly":
                let listing = try CloudSession(client, provider: .minio, profileID: slot).browse()
                try require(!listing.lease.rights.contains(.read) && listing.rows.contains {
                    $0.id.key == Name(key) && $0.id.version == nil && !$0.sizeKnown && $0.stamp == nil
                })
                print("listed")
            #endif
            case "read":
                #if BTFS_S3
                let session = try CloudSession(client, provider: .minio, profileID: slot)
                let listing = try session.browse()
                let selected = try selectedForDownload(listing, key: Name(key), localName: "copy")
                try session.download(selected.id, in: listing, to: root.appendingPathComponent(selected.name))
                print("read")
                #else
                var found = false
                try client.list { if $0 == key { found = true } }
                try require(found)
                try client.download(key, to: root.appendingPathComponent("copy"))
                print("read")
                #endif
            case "abortFixture":
                try require(profile.origin.hasPrefix("http://127.0.0.1:"))
                let journal = try Data(contentsOf: root.appendingPathComponent("upload.json"))
                guard let job = try JSONSerialization.jsonObject(with: journal) as? [String: Any],
                      let session = job["session"] as? String else { throw S3Error.held }
                let url = profile.origin + "/" + profile.bucket + "/" + profile.prefix + "result?uploadId=" + encoded(session)
                let grant = try client.credentials()
                var response = [CChar](repeating: 0, count: 16384)
                let status = s3_request(url, profile.region, grant.access, grant.secret,
                    "DELETE", "x-amz-content-sha256: " + digest(Data()), nil, 0, -1, 0, &response, 16384)
                try require(status == 204)
                print("aborted")
            case "upload":
                client.observe = { event in
                    let log = root.appendingPathComponent("events")
                    let file = try! FileHandle(forWritingTo: log)
                    file.seekToEndOfFile()
                    file.write(Data((event + "\n").utf8))
                    try! file.close()
                    if env["STOP"] == event { kill(getpid(), SIGKILL) }
                }
                let upload = Multipart(client: client, pageSize: Int(env["PAGE"] ?? "1") ?? 1,
                    policy: { target, session, stopped, verified, allowed in
                        try decide(["multipart", target, session] + [stopped, verified, allowed].map { $0 ? "yes" : "no" })
                    }, assess: { bytes, comparison in
                        try decide(["integrity", String(bytes), String(UInt64(Date().timeIntervalSince1970)), comparison])
                    }, cancelled: { env["CANCEL"] != nil })
                #if BTFS_S3
                let session = try CloudSession(client, provider: .minio, profileID: slot)
                let choice = try selectedForUpload(root.appendingPathComponent("source"), remote: session.lease,
                                                   key: Name(profile.prefix + "result"))
                print(try session.upload(choice.key, source: choice.url, approveReadBack: true, worker: upload))
                #else
                let proof = try upload.run(source: root.appendingPathComponent("source"), key: profile.prefix + "result")
                print(proof.result)
                #endif
            default: throw S3Error.held
            }
        }
        catch let error as S3Error { print(error); exit(2) }
        catch {
            #if BTFS_S3
            if case LocationError.denied = error { print("denied"); exit(2) }
            #endif
            print("held")
            exit(2)
        }
    }
}
