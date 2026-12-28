import Foundation

@main
struct ReservationProbe {
    static func main() {
        do { try run(Array(CommandLine.arguments.dropFirst())) }
        catch { print("held", error); exit(2) }
    }

    static func run(_ args: [String]) throws {
        let root = FileManager.default.currentDirectoryPath
        let db = try Reservations(directory: URL(fileURLWithPath: root + "/shared"),
                                  provision: args[0] == "init")
        if args[0] == "init" { return }
        let receipt = URL(fileURLWithPath: root + "/" + args[1])
        try db.transaction {
            switch args[0] {
            case "read", "write":
                var claim = Claim(owner: UUID(), generation: 1)
                for relative in args.dropFirst(2) {
                    let path = try LocalPath(root: root, relative: relative)
                    path.protect(args[0] == "read" ? .read : .exclusive, in: &claim)
                }
                try db.register(claim)
                try JSONEncoder().encode(claim).write(to: receipt, options: .withoutOverwriting)
            case "resume", "release":
                let claim = try JSONDecoder().decode(Claim.self, from: Data(contentsOf: receipt))
                if args[0] == "resume" { try db.verify(claim) }
                else { try db.release(claim) }
            case "select":
                let choice = ConflictChoice(rawValue: args[6])!
                let result = try Publication.select(in: db, root: root, input: args[2],
                    staging: args[3], destination: args[4], requested: args[5], policy: choice)
                switch result {
                case .ready(let plan):
                    try JSONEncoder().encode(plan).write(to: receipt, options: .withoutOverwriting)
                    print(plan.name)
                case .ask: print("ask")
                case .skip: print("skip")
                case .compare:
                    let old = root + "/" + args[4] + "/" + args[5]
                    print(FileManager.default.contentsEqual(atPath: root + "/" + args[2],
                                                            andPath: old) ? "same" : "different")
                case .hold: print("hold")
                }
            case "publish":
                let plan = try JSONDecoder().decode(Publication.self, from: Data(contentsOf: receipt))
                let verified = FileManager.default.contentsEqual(atPath: plan.source.path,
                                                                 andPath: plan.partial.path)
                try plan.publish(in: db, controlled: args[2] != "unsafe", verified: verified) {
                    try Data([1]).write(to: receipt.appendingPathExtension("intent"),
                                        options: .withoutOverwriting)
                    if args[2] == "race" {
                        try Data("rival".utf8).write(to: URL(fileURLWithPath: plan.parent.path + "/" + plan.name),
                                                     options: .withoutOverwriting)
                    }
                }
            default: throw ReservationError.unsafe
            }
        }
        if ProcessInfo.processInfo.environment["CRASH_AFTER_COMMIT"] == "1" {
            kill(getpid(), SIGKILL)
        }
    }
}
