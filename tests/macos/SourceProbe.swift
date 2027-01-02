import Foundation

@main
struct SourceProbe {
    static func main() {
        do { try run() }
        catch { print("held", error); exit(2) }
    }

    static func run() throws {
        let args = CommandLine.arguments
        let root = FileManager.default.currentDirectoryPath
        let base = URL(fileURLWithPath: root)
        let env = ProcessInfo.processInfo.environment
        let shared = base.appendingPathComponent("shared")
        let db = try Reservations(directory: shared, provision: args[1] == "init")
        let ledger = try SourceCleanup(rights: db, journal: base.appendingPathComponent("private.sqlite"),
                                       root: root, name: "source", create: args[1] == "init")
        let controlled = { env["FOREIGN"] == nil }
        switch args[1] {
        case "init":
            let plans = try JSONDecoder().decode([SourcePlan].self, from: Data(args[2].utf8))
            try ledger.accept(plans, controlled: controlled())
        case "reader":
            try db.transaction {
                var claim = Claim(owner: UUID(), generation: 1)
                try LocalPath(root: root, relative: "source").protect(.read, in: &claim)
                try db.register(claim)
            }
        case "record", "veto":
            let veto = args[1] == "veto"
            let digest = veto ? nil : try sourceDigest(root + "/target" + args[2])
            try ledger.record(route: UInt64(args[2])!, digest: digest, version: env["VERSION"],
                              utc: UInt64(args[3])!, veto: veto)
        case "status": break
        default:
            let command: SourceCleanup.Command
            switch args[1] {
            case "clean": command = .clean
            case "pause": command = .pause
            case "resume": command = .resume
            case "cancel": command = .cancel
            case "keep": command = .keep
            case "release": command = .release(1)
            case "retry": command = .retry
            default: throw ReservationError.unsafe
            }
            let id = env["COMMAND"].flatMap(UUID.init(uuidString:)) ?? UUID()
            let row = try ledger.perform(command, id: id, expected: UInt64(args[2])!, now: UInt64(args[3])!,
                authorized: { env["DENY"] == nil }, controlled: controlled, observe: { route in
                    if env["LOOPBACK"] != nil {
                        print("observe", route.id)
                        fflush(stdout)
                        guard let response = readLine(), !response.isEmpty else { throw ReservationError.unsafe }
                        return route.versioned ? (nil, response) : (response, nil)
                    }
                    let path = root + "/target" + String(route.id)
                    if route.versioned {
                        // A fresh version stamp from the private loopback service.
                        return (nil, try String(contentsOfFile: path + ".version", encoding: .utf8))
                    }
                    return (try sourceDigest(path), nil)
                }, policy: { values in
                    let child = Process()
                    let output = Pipe()
                    let input = Pipe()
                    child.executableURL = URL(fileURLWithPath: args[0]).deletingLastPathComponent().appendingPathComponent("policy")
                    child.arguments = ["source"]
                    child.standardInput = input
                    child.standardOutput = output
                    child.environment = [:]
                    try child.run()
                    try input.fileHandleForWriting.write(contentsOf: Data(values.map(String.init).joined(separator: " ").utf8))
                    try input.fileHandleForWriting.close()
                    let result = output.fileHandleForReading.readDataToEndOfFile()
                    child.waitUntilExit()
                    guard child.terminationStatus == 0 else { throw ReservationError.unsafe }
                    return String(decoding: result, as: UTF8.self)
                }, event: { step in
                    if env["CRASH"] == step { kill(getpid(), SIGKILL) }
                    if step == "before" && env["FAIL"] != nil { throw ReservationError.unsafe }
                    if step == "before" && env["CHANGE"] != nil {
                        try Data([0]).write(to: base.appendingPathComponent("target1"))
                    }
                    if step == "after" {
                        try Data().write(to: base.appendingPathComponent("effect"), options: .withoutOverwriting)
                    }
                })
            print(row.sequence, row.state, row.decision)
            return
        }
        let row = try ledger.status()
        print(row.sequence, row.state, row.decision)
    }
}
