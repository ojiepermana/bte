import AppKit

private let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
private let fm = FileManager.default

private func require(_ ok: @autoclosure () throws -> Bool, _ message: String) rethrows {
    if try !ok() { fatalError(message) }
}

private func held(_ body: () throws -> Void) {
    do { try body(); fatalError("unsafe transition") } catch {}
}

private func directory() throws -> URL {
    let url = root.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: url, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    return url
}

private func lease(_ location: Location) -> Lease {
    Lease(location: location, session: UUID(), rights: [.list, .details, .read, .write, .remove],
          expires: Date().addingTimeInterval(600), production: false)
}

private func listing(_ provider: Provider, _ entries: [Entry] = []) throws -> Listing {
    let account = Account(provider: provider, profile: UUID(), revision: 1, alias: Name(provider.rawValue))
    let grant = lease(Location(account: account, bucket: provider.cloud ? "test" : "", prefix: ""))
    var list = Listing(grant)
    try list.append(LocationPage(lease: grant, cursor: nil, next: nil, truncated: false, entries: entries))
    return list
}

// Offline adapter. The final name is bound to a private inode by exclusive
// link. A same-size replacement cannot be adopted as the original operation.
private final class Disk: TransferEndpoint {
    var grant: Lease
    var capacity = UInt64.max
    var interrupt = false, loseReply = false, stale = false
    var uploads = 0, sent = 0
    init(_ location: Location) { grant = lease(location) }
    func current() -> Lease { grant }
    func remainingCapacity() -> UInt64 { capacity }
    func part(_ target: TransferTarget) -> URL { root.appendingPathComponent(target.operation.uuidString) }
    func final(_ target: TransferTarget) -> URL {
        root.appendingPathComponent(opaque(target.location.account.profile.uuidString + "/" + target.key.text))
    }
    func stage(_ file: TransferFile, to target: TransferTarget, lease: Lease, check: () throws -> Void) throws {
        let bytes = try Data(contentsOf: URL(fileURLWithPath: file.revision.path))
        let path = part(target)
        var prefix = fm.fileExists(atPath: path.path) ? try Data(contentsOf: path) : Data()
        guard bytes.starts(with: prefix) else { throw LocationError.stale }
        try check()
        let end = interrupt ? bytes.count * 72 / 100 : bytes.count
        sent += end - prefix.count
        prefix.append(bytes[prefix.count..<end])
        try prefix.write(to: path, options: .atomic)
        if interrupt { throw LocationError.cancelled }
        guard try sourceDigest(path.path) == file.digest else { throw LocationError.stale }
    }
    func publishIfAbsent(_ target: TransferTarget, lease: Lease) throws {
        guard grant == lease, !stale else { throw LocationError.stale }
        try fm.linkItem(at: part(target), to: final(target))
        uploads += 1
        if loseReply { throw LocationError.reconcile }
    }
    func inspect(_ target: TransferTarget, lease: Lease) throws -> TransferProof {
        let path = final(target).path
        var a = stat(), b = stat()
        guard !stale, lstat(path, &a) == 0, lstat(part(target).path, &b) == 0,
              a.st_ino == b.st_ino, a.st_mode & S_IFMT == S_IFREG else { throw LocationError.reconcile }
        return TransferProof(target: target, digest: try sourceDigest(path), bytes: UInt64(a.st_size),
                             version: target.location.account.provider.cloud ? String(a.st_ino) : nil)
    }
}

private func policy(_ values: [UInt64]) throws -> String {
    let child = Process(), output = Pipe(), input = Pipe()
    child.executableURL = root.appendingPathComponent("policy")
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
}

private final class Fixture {
    let folder: URL
    let rights: Reservations
    let origin: Listing
    let targets: [Listing]
    let disks: [Disk]
    var exclusive = true

    init(_ providers: [Provider]) throws {
        folder = try directory()
        rights = try Reservations(directory: directory(), provision: true)
        try fm.createDirectory(at: folder.appendingPathComponent("dir"), withIntermediateDirectories: false)
        var rows = [Entry(id: Entry.ID(key: "dir/", kind: .prefix, version: nil), bytes: 0)]
        for (name, count) in [("dir/a", 100), ("dir/b", 37)] {
            let url = folder.appendingPathComponent(name)
            try Data(repeating: 42, count: count).write(to: url)
            rows.append(Entry(id: Entry.ID(key: Name(name), kind: .file, version: nil), bytes: UInt64(count),
                              checksum: try sourceDigest(url.path)))
        }
        origin = try listing(.local, rows)
        targets = try providers.map { try listing($0) }
        disks = targets.map { Disk($0.lease.location) }
    }

    func plan(_ mode: SourcePlan.Mode = .copy) throws -> TransferPlan {
        try TransferPlan(root: folder.path, inventory: origin, selected: [origin.rows[1].id],
                         destinations: targets, mode: mode, duration: mode == .retain ? 3_600_000 : 0)
    }

    func open(_ plan: TransferPlan, in batch: URL? = nil) throws -> TransferWorker {
        let access = TransferWorker.Access(source: { self.origin.lease }, exclusive: { _ in self.exclusive },
            endpoint: { location in
                guard let disk = self.disks.first(where: { $0.grant.location == location })
                    else { throw LocationError.stale }
                return disk
            }, policy: policy)
        return try TransferWorker(directory: batch ?? directory(), rights: rights, access: access, accepting: plan)
    }
}

@main
struct TransferProbe {
    @MainActor
    static func main() throws {
        _ = NSApplication.shared
        let batch = root.appendingPathComponent("batch")
        switch CommandLine.arguments[1] {
        case "crash":
            let f = try Fixture([.sftp])
            let plan = try TransferPlan(root: f.folder.path, inventory: f.origin,
                                        selected: [f.origin.rows[0].id], destinations: f.targets)
            let registry = root.appendingPathComponent("registry")
            try fm.createDirectory(at: registry, withIntermediateDirectories: false)
            let rights = try Reservations(directory: registry, provision: true)
            let access = TransferWorker.Access(source: { f.origin.lease }, exclusive: { _ in true },
                                              endpoint: { _ in f.disks[0] }, policy: policy)
            let failed = try directory()
            held {
                _ = try TransferWorker(directory: failed, rights: rights, access: access, accepting: plan) { index in
                    if index == 0 { throw LocationError.cancelled }
                }
            }
            held { _ = try TransferWorker(directory: failed, rights: rights, access: access) }
            let pending = root.appendingPathComponent("pending")
            try fm.createDirectory(at: pending, withIntermediateDirectories: false)
            _ = try TransferWorker(directory: pending, rights: rights, access: access, accepting: plan) { index in
                if index == plan.files.count { kill(getpid(), SIGKILL) }
            }
            fatalError("missing crash")
        case "recover":
            let pending = root.appendingPathComponent("pending")
            let plan = try JSONDecoder().decode(TransferPlan.self, from: Data(contentsOf: pending.appendingPathComponent("plan.json")))
            let rights = try Reservations(directory: root.appendingPathComponent("registry"))
            let access = TransferWorker.Access(source: { lease(plan.source) }, exclusive: { _ in true },
                                               endpoint: { _ in fatalError("unexpected upload") }, policy: policy)
            held { _ = try TransferWorker(directory: pending, rights: rights, access: access) }
            try rights.transaction {
                for file in plan.files {
                    var claim = Claim(owner: UUID(), generation: 1)
                    file.revision.protect(.exclusive, in: &claim)
                    try rights.register(claim)
                    try rights.release(claim)
                }
            }
            _ = try TransferWorker(directory: directory(), rights: rights, access: access, accepting: plan)
            print("TF18 · partial acceptance and crash before COMMIT rolled back, new approval accepted")
        case "start":
            let f = try Fixture([.sftp, .aws])
            try fm.createDirectory(at: batch, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            let panel = TransferPanel(inventory: f.origin, targets: f.targets, exclusive: true)
            var accepted: TransferPlan?
            panel.preview = { ids, indices, mode, milliseconds in
                try TransferPlan(root: f.folder.path, inventory: f.origin, selected: ids,
                                 destinations: indices.map { f.targets[$0] } + [f.targets[0]],
                                 mode: mode, duration: milliseconds)
            }
            panel.submit = { accepted = $0 }
            require(panel.mode.titleOfSelectedItem == "Salin", "default")
            for item in panel.sources + panel.destinations { item.performClick(nil) }
            panel.mode.selectItem(at: 1)
            panel.review.performClick(nil)
            panel.accept.performClick(nil)
            guard let plan = accepted else { fatalError("preview") }
            require(plan.files.count == 2 && plan.bytes == 137 && plan.deliveryBytes == 274, "totals")
            let rightsDir = root.appendingPathComponent("shared")
            try fm.createDirectory(at: rightsDir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            let rights = try Reservations(directory: rightsDir, provision: true)
            let access = TransferWorker.Access(source: { f.origin.lease }, exclusive: { _ in true },
                endpoint: { $0 == f.targets[0].lease.location ? f.disks[0] : f.disks[1] }, policy: policy)
            let worker = try TransferWorker(directory: batch, rights: rights, access: access, accepting: plan)
            held { _ = try TransferWorker(directory: batch, rights: rights, access: access) }
            try worker.run(0, 0, action: .ready) { 10 }
            f.disks[1].interrupt = true
            held { try worker.run(0, 1, action: .ready) { 11 } }
            try require(worker.phases(0) == [.verified, .ready] && f.disks[1].sent == 72, "partial")
            panel.display(plan, rows: [(try worker.status(0), try worker.phases(0))])
            require((panel.results.arrangedSubviews.first as? NSTextField)?.stringValue.contains("1 dari 2") == true, "summary")
            try require(worker.decide(0, .evaluate, now: 11).state == "open", "hold")
            print("TF07 · 2 file, 137 byte, 274 terkirim dalam rencana. TF11 · 1 dari 2, 72%")
        case "resume":
            let plan = try JSONDecoder().decode(TransferPlan.self, from: Data(contentsOf: batch.appendingPathComponent("plan.json")))
            let disks = plan.files[0].targets.map { Disk($0.location) }
            let access = TransferWorker.Access(source: { lease(plan.source) }, exclusive: { _ in true },
                endpoint: { $0 == disks[0].grant.location ? disks[0] : disks[1] }, policy: policy)
            let worker = try TransferWorker(directory: batch, rights: Reservations(directory: root.appendingPathComponent("shared")), access: access)
            held { try worker.run(0, 0, action: .ready) { 15 } }
            try worker.run(0, 1, action: .ready) { 20 }
            require(disks[0].sent == 0 && disks[1].sent == 28, "only remaining bytes")
            try require(worker.decide(0, .evaluate, now: 21).state == "deleted", "move")
            require(fm.fileExists(atPath: plan.files[1].revision.path), "sibling")
            print("TF11 · restart 2/2, SFTP 0, S3 28, saudara utuh")
        default: try decisions()
        }
    }

    @MainActor
    static func decisions() throws {
        let hour = try Fixture([.sftp])
        let ui = TransferPanel(inventory: hour.origin, targets: hour.targets, exclusive: true)
        var accepted: TransferPlan?
        ui.preview = { ids, _, mode, duration in
            try TransferPlan(root: hour.folder.path, inventory: hour.origin, selected: ids,
                             destinations: hour.targets, mode: mode, duration: duration)
        }
        ui.submit = { accepted = $0 }
        ui.sources[1].performClick(nil)
        ui.destinations[0].performClick(nil)
        ui.mode.selectItem(at: 2)
        ui.duration.stringValue = String(UInt64.max)
        ui.review.performClick(nil)
        require(!ui.accept.isEnabled, "overflow")
        ui.duration.stringValue = "3600"
        ui.review.performClick(nil)
        ui.accept.performClick(nil)
        guard let selected = accepted, selected.duration == 3_600_000 else { fatalError("milliseconds") }
        let timer = try hour.open(selected)
        try timer.run(0, 0, action: .ready) { 10 }
        try require(timer.decide(0, .evaluate, now: 3_600_009).state == "open", "before hour")
        try require(timer.decide(0, .evaluate, now: 3_600_010).state == "deleted", "exact hour")

        let copy = try Fixture([.sftp])
        let home = try directory()
        let copied = try copy.plan()
        var reader = Claim(owner: UUID(), generation: 1)
        copied.files[0].revision.protect(.read, in: &reader)
        try copy.rights.transaction { try copy.rights.register(reader) }
        let accessCopy = TransferWorker.Access(source: { copy.origin.lease }, exclusive: { _ in true },
                                              endpoint: { _ in copy.disks[0] }, policy: policy)
        do {
            let first = try copy.open(copied, in: home)
            held { try first.decide(0, .releaseCopy, now: 1) }
            try first.run(0, 0, action: .ready) { 2 }
            let panel = TransferPanel(inventory: copy.origin, targets: copy.targets, exclusive: false)
            panel.display(copied, rows: [(try first.status(0), try first.phases(0))])
            panel.decide = { i, decision in try! first.decide(i, decision, now: 3) }
            (panel.results.arrangedSubviews.last as? NSButton)?.performClick(nil)
            panel.decide = nil
        }
        let reopened = try TransferWorker(directory: home, rights: copy.rights, access: accessCopy)
        try require(reopened.status(0).state == "released", "release persisted")
        held { _ = try copy.open(copy.plan(.move)) }
        try copy.rights.transaction { try copy.rights.release(reader) }
        _ = try copy.open(copy.plan(.move))
        require(copy.disks[0].uploads == 1 && fm.fileExists(atPath: copied.files[0].revision.path), "release only")
        print("TF13 · explicit release after copy, foreign reader preserved. UI retention 3600000 ms OK")
        let multi = try Fixture([.sftp, .aws])
        let plan = try TransferPlan(root: multi.folder.path, inventory: multi.origin,
                                    selected: [multi.origin.rows[0].id], destinations: multi.targets)
        let endpoints = try multi.targets.map { QualificationEndpoint(try QualificationStore($0.lease.location, parent: root)) }
        let access = TransferWorker.Access(source: { multi.origin.lease }, exclusive: { _ in false },
            endpoint: { $0 == endpoints[0].store.location ? endpoints[0] : endpoints[1] }, policy: policy)
        let batch = try directory()
        let transfer = try TransferWorker(directory: batch, rights: multi.rights, access: access, accepting: plan)
        try Data(repeating: 0, count: 100).write(to: URL(fileURLWithPath: plan.files[0].revision.path), options: .atomic)
        endpoints[1].store.loseReply = true
        let failures = transfer.sendReady { 1 }
        require(failures.count == 3, "two stale routes, one missing response")
        try require(transfer.phases(0) == [.ready, .ready], "changed file")
        try require(transfer.phases(1) == [.verified, .uncertain], "sibling proceeds")
        try transfer.run(1, 1, action: .uncertain) { 2 }
        try require(transfer.phases(1) == [.verified, .verified], "022 adoption")
        require(endpoints.allSatisfy { $0.store.entries.count == 1 } &&
                plan.files.allSatisfy { fm.fileExists(atPath: $0.revision.path) }, "copy preserved both")
        let replaced = try Fixture([.aws])
        let retention = try replaced.open(replaced.plan(.retain))
        try retention.run(0, 0, action: .ready) { 10 }
        let file = URL(fileURLWithPath: retention.plan.files[0].revision.path)
        try Data([7]).write(to: file, options: .atomic)
        held { try retention.decide(0, .evaluate, now: 3_600_010) }
        try require(Data(contentsOf: file) == Data([7]), "replacement survived")
        let missing = try Fixture([.minio])
        let lost = try missing.open(missing.plan(.move))
        try lost.run(0, 0, action: .ready) { 1 }
        try fm.removeItem(at: missing.disks[0].final(lost.plan.files[0].targets[0]))
        try require(lost.decide(0, .evaluate, now: 2).state == "open", "lost destination")
        let early = try Fixture([.sftp])
        let cancel = try early.open(early.plan(.retain))
        try cancel.decide(0, .cancelRetention, now: 1)
        try cancel.run(0, 0, action: .ready) { 2 }
        try require(cancel.status(0).state == "kept", "early cancellation")
        print("TF07 · 022 Salin, stale file held, sibling 2/2. TF18 · replacements and missing results held")
        for kind in [Provider.aws, .minio, .r2] {
            let f = try Fixture([kind]), disk = f.disks[0]
            let plan = try f.plan(), worker = try f.open(plan)
            disk.loseReply = true
            held { try worker.run(0, 0, action: .ready) { 1 } }
            try require(worker.phases(0) == [.uncertain], "missing response")
            held { try worker.run(0, 0, action: .ready) { 2 } }
            let panel = TransferPanel(inventory: f.origin, targets: f.targets, exclusive: false)
            require(panel.mode.numberOfItems == 1 && !panel.reason.stringValue.isEmpty, "copy only")
            panel.display(plan, rows: [(try worker.status(0), try worker.phases(0))])
            panel.route = { i, j, phase in try! worker.run(i, j, action: phase) { 3 } }
            (panel.results.arrangedSubviews.last as? NSButton)?.performClick(nil)
            try require(worker.phases(0) == [.verified] && disk.uploads == 1, "reconcile")
            held { try worker.decide(0, .evaluate, now: 4) }
        }
        let f = try Fixture([.gcs]), disk = f.disks[0]
        f.exclusive = false
        held { _ = try f.open(f.plan(.move)) }
        let worker = try f.open(f.plan())
        disk.capacity = 99
        held { try worker.run(0, 0, action: .ready) { 1 } }
        disk.capacity = 100
        let grant = disk.grant
        disk.grant = Lease(location: grant.location, session: UUID(), rights: [.read],
                           expires: grant.expires, production: false)
        held { try worker.run(0, 0, action: .ready) { 1 } }
        require(disk.sent == 0, "preflight")
        disk.grant = grant
        disk.stale = true
        held { try worker.run(0, 0, action: .ready) { 1 } }
        held { try worker.run(0, 0, action: .uncertain) { 1 } }
        require(disk.uploads == 0, "generation")
        let changed = try Fixture([.sftp])
        let replacement = try changed.open(changed.plan(.move))
        try Data(repeating: 0, count: 100).write(to: URL(fileURLWithPath: replacement.plan.files[0].revision.path), options: .atomic)
        held { try replacement.run(0, 0, action: .ready) { 1 } }
        require(changed.disks[0].sent == 0, "revision")
        let retained = try Fixture([.aws])
        let keep = try retained.open(retained.plan(.retain))
        try keep.run(0, 0, action: .ready) { 10 }
        try require(keep.decide(0, .evaluate, now: 3_600_009).state == "open", "deadline")
        try require(keep.decide(0, .cancelRetention, now: 3_600_009).state == "kept", "cancel")
        try require(keep.decide(0, .evaluate, now: 4_000_000).state == "kept", "keep")
        let move = try Fixture([.sftp])
        let retry = try move.open(move.plan(.move))
        try retry.run(0, 0, action: .ready) { 10 }
        var other = Claim(owner: UUID(), generation: 1)
        retry.plan.files[0].revision.protect(.read, in: &other)
        try move.rights.transaction { try move.rights.register(other) }
        held { try retry.decide(0, .evaluate, now: 20) }
        held { _ = try move.open(move.plan(.move)) }
        try move.rights.transaction { try move.rights.release(other) }
        held {
            try retry.decide(0, .evaluate, now: 21) { if $0 == "before" { throw LocationError.denied } }
        }
        try require(retry.status(0).state == "failed", "intent")
        try require(retry.decide(0, .retryDeletion, now: 22).state == "deleted", "retry")
        require(move.disks[0].uploads == 1, "no resend")
        print("TF10, TF13, TF18 · adoption, generation, permissions, capacity, revision, retention and delete retry OK")
    }
}
