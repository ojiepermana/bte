import Foundation

@main
struct CopyProbe {
    // Resolve the trusted companion beside this test executable.
    static func assess(bytes: UInt64, time: Date, expected: String,
                       observed: String?) throws -> LocalEvidence.Result {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
            .deletingLastPathComponent().appendingPathComponent("policy")
        let comparison = observed.map { $0 == expected ? "equal" : "different" } ?? "unknown"
        process.arguments = ["integrity", String(bytes), String(UInt64(time.timeIntervalSince1970)), comparison]
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let result = LocalEvidence.Result(rawValue: String(decoding: data, as: UTF8.self))
        else { throw ReservationError.reconcile }
        return result
    }

    static func main() {
        do {
            let args = Array(CommandLine.arguments.dropFirst())
            guard args.count >= 2 else { throw ReservationError.unsafe }
            let root = FileManager.default.currentDirectoryPath
            let db = try Reservations(directory: URL(fileURLWithPath: root + "/shared"),
                                      provision: args[0] == "init")
            if args[0] == "init" { return }
            let step = ProcessInfo.processInfo.environment["CLOCK_STEP"].flatMap(Double.init)
            var tick = 0.0
            let clock: () -> TimeInterval = {
                guard let step else { return ProcessInfo.processInfo.systemUptime }
                tick += step
                return tick
            }
            let copy = try LocalCopy(root: root, job: args[1], db: db, controlled: true,
                                     spaceLimit: ProcessInfo.processInfo.environment["SPACE"].flatMap(UInt64.init),
                                     clock: clock) { point in
                if ProcessInfo.processInfo.environment["STOP_AT"] == point.rawValue {
                    kill(getpid(), SIGKILL)
                }
            }
            switch args[0] {
            case "list": for name in try copy.list() { print(name) }
            case "start" where args.count == 4: try copy.start(input: args[2], requested: args[3])
            case "resume", "verify":
                let proof = try copy.resume(readBack: args[0] == "verify", assess: assess)
                print(String(decoding: try JSONEncoder().encode(proof), as: UTF8.self))
                if proof.result == .isolated { exit(3) }
            default: throw ReservationError.unsafe
            }
        } catch { print("held"); exit(2) }
    }
}
