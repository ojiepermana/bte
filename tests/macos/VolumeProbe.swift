import Foundation

@main
struct VolumeProbe {
    static func main() {
        do { try exercise() }
        catch { print("held", error); exit(2) }
    }

    static func exercise() throws {
        let args = CommandLine.arguments
        let action = args[1]
        let mode = args[2]
        let file = URL(fileURLWithPath: "receipt")
        let share = mode == "mounted" ? "synthetic-share" : nil
        let current = FileManager.default.currentDirectoryPath
        if action == "absent" {
            // An absent subdirectory alone is not evidence of an unmount.
            var mounts: UnsafeMutablePointer<statfs>?
            let count = getmntinfo(&mounts, MNT_NOWAIT)
            guard count > 0, let mounts else { throw ReservationError.unsafe }
            for index in 0..<Int(count) {
                let path = withUnsafeBytes(of: &mounts[index].f_mntonname) {
                    Array($0.prefix(while: { $0 != 0 }))
                }
                if path == Array(args[3].utf8) { throw ReservationError.unsafe }
            }
            return
        }
        if action == "identify" {
            guard let kind = VolumeRoot.Kind(rawValue: mode) else { throw ReservationError.unsafe }
            let root = try VolumeRoot(args[3], kind: kind, shareID: share)
            let fd = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
            guard fd >= 0 else { throw ReservationError.unsafe }
            let directory = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            try root.check(directory, shareID: share)
            var fs = statfs()
            guard fstatfs(fd, &fs) == 0 else { throw ReservationError.unsafe }
            let mount = withUnsafeBytes(of: &fs.f_mntonname) {
                String(bytes: $0.prefix(while: { $0 != 0 }), encoding: .utf8)
            }
            guard let mount, mount != "/", !mount.isEmpty else { throw ReservationError.unsafe }
            let identity = ["mount": mount, "volume": root.volume, "inode": String(root.parent)]
            print(String(decoding: try JSONEncoder().encode(identity), as: UTF8.self))
            return
        }
        let receipt: VolumeReceipt?
        let transfer: VolumeTransfer
        if action == "start" {
            guard let kind = VolumeRoot.Kind(rawValue: mode) else { throw ReservationError.unsafe }
            let volume = try VolumeRoot(args[3], kind: kind, shareID: share)
            let local = try VolumeRoot(current + "/local", kind: .local)
            let upload = args[4] == "upload"
            transfer = VolumeTransfer(owner: UUID(), generation: 1, source: upload ? local : volume,
                                      input: args[4] == "downloadPart" ? "part" : "source",
                                      target: upload ? volume : local, part: "part")
            receipt = nil
        } else {
            let saved = try JSONDecoder().decode(VolumeReceipt.self, from: Data(contentsOf: file))
            transfer = saved.job
            receipt = saved
        }
        if action == "list" {
            try transfer.target.list(shareID: share, allowed: { true }) { print($0) }
            return
        }
        let result = try transfer.run(saved: receipt, shareID: share, controlled: action != "uncontrolled",
                                      permit: { op, _ in action != "denied" || op != .write }) { record in
            try JSONEncoder().encode(record).write(to: file, options: .atomic)
            if action == "start" && record.end > 0 && record.end < record.bytes { exit(3) }
        }
        print(result.sha256)
    }
}
