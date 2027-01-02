import Foundation

@main
struct GCSProbe {
    #if BTFS_GCS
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
        #if BTFS_GCS
        setenv("CFFIXED_USER_HOME", FileManager.default.currentDirectoryPath, 1)
        setenv("HOME", FileManager.default.currentDirectoryPath, 1)
        #endif
        do {
            let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            var info = stat()
            try require(lstat(root.path, &info) == 0 && info.st_uid == geteuid() &&
                        info.st_mode & S_IFMT == S_IFDIR && info.st_mode & 0o077 == 0)
            let args = CommandLine.arguments
            try require(args.count >= 3)
            let command = args[1], key = args[2]
            let profile = try JSONDecoder().decode(Profile.self, from: Data(contentsOf: root.appendingPathComponent("profile")))
            let token = readLine() ?? ""
            var client = GCS(profile: profile, directory: root, borrow: {
                let grant = try JSONDecoder().decode(Grant.self, from: Data(contentsOf: root.appendingPathComponent("grant")))
                return (grant, token)
            }, decide: decide)
            #if !GCS_QUALIFICATION
            client.observe = { step in
                if ProcessInfo.processInfo.environment["STOP"] == step { kill(getpid(), SIGKILL) }
            }
            #endif
            let store = try UploadStore(root)
            switch command {
            case "rewrite":
                try require(args.count == 5)
                print(try client.rewrite(key, to: args[3], generation: args[4]))
            case "pause":
                try store.pause()
                print("paused")
            case "resume":
                try store.resume()
                print("ready")
            case "cancel":
                try store.cancel()
                print("cancelled")
            case "upload":
                #if BTFS_GCS
                let session = try CloudSession(client, profileID: slot)
                let choice = try selectedForUpload(root.appendingPathComponent("source"), remote: session.lease,
                                                   key: Name(key))
                let result = try session.upload(choice.key, source: choice.url)
                #else
                let result = try client.upload(key, from: root.appendingPathComponent("source"))
                #endif
                print(result)
            case "read":
                #if BTFS_GCS
                let session = try CloudSession(client, profileID: slot)
                let listing = try session.browse()
                let selected = try selectedForDownload(listing, key: Name(key), localName: "copy")
                try session.download(selected.id, in: listing, to: root.appendingPathComponent(selected.name))
                print("read", selected.id.version!.text)
                #else
                var selected: Object?
                try client.list { item in
                    if exact(item.name, key) {
                        try require(selected == nil)
                        selected = item
                    }
                }
                guard let selected else { throw TransferError.held }
                try client.download(key, generation: selected.generation, to: root.appendingPathComponent("copy"))
                print("read", selected.generation, selected.metageneration)
                #endif
            case "patch":
                try require(args.count == 5)
                let result = try client.patch(key, generation: args[3], metageneration: args[4], label: "synthetic")
                print("patched", result.generation, result.metageneration)
            default: throw TransferError.held
            }
        } catch let error as TransferError { print(error); exit(2) }
        catch { print("held"); exit(2) }
    }
}
