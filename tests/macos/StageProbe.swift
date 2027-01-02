import Foundation

@main
struct StageProbe {
    static func decide(_ args: [String]) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            .deletingLastPathComponent().appendingPathComponent("policy")
        process.arguments = args
        process.environment = [:]
        process.standardOutput = output
        try process.run()
        let response = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        try require(process.terminationStatus == 0)
        return String(decoding: response, as: UTF8.self)
    }

    static func main() {
        do {
            let args = CommandLine.arguments
            let env = ProcessInfo.processInfo.environment
            let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).resolvingSymlinksInPath()
            let folder = root.appendingPathComponent("pool")
            let volume = try env["VOLUME"] ?? Staging.identity(folder)
            let margin = UInt64(env["MARGIN"] ?? "") ?? 0
            let stop: (String) -> Void = { step in
                if env["STOP"] == step { kill(getpid(), SIGKILL) }
            }
            var pool = Staging(root: folder, volume: volume, margin: margin, admit: { free, margin, claims, next in
                var args = ["stage", String(free), String(margin), String(next)]
                for claim in claims { args += [String(claim.reserved), String(claim.allocated)] }
                return try decide(args) == "ready"
            })
            pool.spaceLimit = env["SPACE"].flatMap(UInt64.init)
            pool.observe = { step in
                stop(step)
                if step == "created" && env["FAIL_SAVE"] == "1" {
                    // Fail the actual journal write in this child process.
                    signal(SIGXFSZ, SIG_IGN)
                    var limit = rlimit(rlim_cur: 0, rlim_max: 0)
                    guard setrlimit(RLIMIT_FSIZE, &limit) == 0 else { exit(3) }
                }
            }
            if args[1] == "init" {
                try pool.provision()
                return
            }
            let token = readLine() ?? ""
            func endpoint(_ name: String) throws -> GCSStageEndpoint {
                let dir = root.appendingPathComponent(name)
                _ = try UploadStore(dir)
                let profile = try JSONDecoder().decode(Profile.self,
                    from: Data(contentsOf: dir.appendingPathComponent("profile")))
                let client = GCS(profile: profile, directory: dir, borrow: {
                    let grant = try JSONDecoder().decode(Grant.self,
                        from: Data(contentsOf: dir.appendingPathComponent("grant")))
                    return (grant, token)
                }, decide: decide, observe: stop)
                return GCSStageEndpoint(client: client, key: args[2])
            }
            guard let owner = UUID(uuidString: args[3]) else { throw StageError.held }
            let source = try endpoint(args[4])
            let adapter = try source.stage(owner: owner, generation: args[5], crc: args[6],
                size: UInt64(args[7]), approvedLimit: env["LIMIT"].flatMap(UInt64.init),
                targets: args.dropFirst(8).map { try endpoint($0) })
            switch args[1] {
            case "cleanup": try pool.cleanup(adapter)
            case "run": print("verified", try pool.run(adapter).count)
            default: throw StageError.held
            }
        } catch StageError.space { print("space"); exit(2) }
        catch { print("held"); exit(2) }
    }
}
