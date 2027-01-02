import AppKit
import Foundation

func check(_ condition: @autoclosure () throws -> Bool, _ step: String) rethrows {
    if try !condition() { fatalError(step) }
}

func held(_ reason: LocationError, _ run: () throws -> Void) throws {
    do { try run(); fatalError("expected rejection: \(reason)") }
    catch let error as LocationError where error == reason {}
}

func location(_ kind: Provider, _ alias: Name = "reader", bucket: Name = "test") -> Location {
    Location(account: Account(provider: kind, profile: UUID(), revision: 7, alias: alias),
             bucket: kind.cloud ? bucket : "", prefix: "")
}

@main
struct LocationsProbe {
    static let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    static let host = Locations()

    @MainActor
    static func panels() throws {
        _ = NSApplication.shared
        let a = location(.aws), b = location(.aws, "writer")
        var state = Panels(left: Tabs(items: [a, b], index: 0), right: Tabs(items: [b], index: 0),
                           favorites: [[a, b]])
        state.swap()
        let data = try JSONEncoder().encode(state)
        try data.write(to: root.appendingPathComponent("tabs"))
        let restored = try Panels.restore(Data(contentsOf: root.appendingPathComponent("tabs"))) { [a,b].contains($0) }
        check(restored == state && restored.fromRight && restored.right.current == a && restored.left.current == b, "swap")
        try held(.stale) { _ = try Panels.restore(data) { $0 == b } }
        let store = try QualificationStore(a, parent: root)
        let lease = try store.current()
        func object(_ key: Name, _ version: Name = "1", kind: Entry.Kind = .object) -> Entry {
            Entry(id: Entry.ID(key: key, kind: kind, version: version), bytes: 0, type: "text/plain",
                  modified: "2026", checksum: "CRC32C", storage: "standard", metadata: ["tag":"synthetic"])
        }
        let rows = [object("a/"), object("a/", kind: .prefix), object("a"), object("a/b"),
                    object("A"), object("é"), object("e\u{301}"), object("a","2"), object("../x")]
        var listing = Listing(lease)
        let ordered = rows.sorted { $0.id.key.text.utf8.lexicographicallyPrecedes($1.id.key.text.utf8) }
        func page(_ cursor: Name?, _ next: Name?, _ rows: [Entry]) -> LocationPage {
            LocationPage(lease: lease, cursor: cursor, next: next, truncated: next != nil, entries: rows)
        }
        try listing.append(page(nil, "opaque+/?", []))
        try listing.append(page("opaque+/?", "2", Array(ordered.prefix(3))))
        try listing.append(page("2", nil, Array(ordered.dropFirst(3))))
        check(listing.complete && listing.rows.count == 9, "missing entry")
        for row in rows where row.leaf {
            try held(.mapping) { _ = try listing.mapping(row, occupied: []) }
            try check(listing.mapping(row, occupied: [], choice: "other") == "other", "new name")
        }
        var reversed = Listing(lease)
        try reversed.append(page(nil, "next", [object("z")]))
        try held(.partial) { try reversed.append(page("next", nil, [object("a")])) }
        var unordered = Listing(lease)
        try held(.partial) { try unordered.append(page(nil, nil, [object("b"), object("a")])) }
        var invalid = Listing(lease)
        try invalid.append(page(nil, "a", []))
        try held(.partial) { try invalid.append(page("a", "a", [])) }
        check(!invalid.complete, "cycle")
        let workspace = LocationWorkspace(restored)
        let panel = workspace.right, other = workspace.left
        check(!workspace.transfer.isEnabled && panel.listing == nil && other.listing == nil, "restore side effect")
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 840, height: 480),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = workspace.view
        workspace.display(listing, onRight: true)
        workspace.display(try host.browse(QualificationStore(b, parent: root)), onRight: false)
        workspace.exchange.performClick(nil)
        check(workspace.left.listing?.lease == lease && !workspace.transfer.isEnabled, "wrong account")
        workspace.exchange.performClick(nil)
        panel.objects.selectItem(at: ordered.firstIndex { $0.id == rows[0].id }!)
        panel.objects.sendAction(panel.objects.action, to: panel.objects.target)
        check(panel.detail.stringValue.contains("0 byte") && panel.detail.stringValue.contains("standard") &&
              panel.detail.stringValue.contains("synthetic") && panel.detail.stringValue.contains("Versi 1") &&
              panel.remove.isHidden && !panel.copy.isHidden && panel.enter.isHidden, "metadata")
        var selection: Entry.ID?
        workspace.chooseName = { _, _ in "another" }
        workspace.submit = { _, id, _, choice in if choice == "another" { selection = id } }
        panel.copy.performClick(nil)
        check(selection == rows[0].id, "copy action")
        var opened: Location?
        workspace.browse = { value, _ in opened = value }
        panel.objects.selectItem(at: ordered.firstIndex { $0.id == rows[1].id }!)
        panel.objects.sendAction(panel.objects.action, to: panel.objects.target)
        panel.enter.performClick(nil)
        check(opened?.prefix == "a/", "prefix")
        let home = location(.gcs, bucket: "")
        let buckets = try QualificationStore(home, parent: root)
        let grant = try buckets.current()
        var names = Listing(grant)
        for i in 0..<3 {
            let entry = Entry(id: Entry.ID(key: Name("bucket-\(i)"), kind: .bucket, version: nil), bytes: 0)
            try names.append(LocationPage(lease: grant, cursor: names.cursor, next: i == 2 ? nil : Name(String(i)),
                                          truncated: i < 2, entries: [entry]))
        }
        panel.open = { opened = $0 }
        panel.display(Tabs(items: [home], index: 0), names)
        panel.enter.performClick(nil)
        check(opened?.bucket == "bucket-0" && names.rows.count == 3, "buckets")
        store.rights = [.list]
        let limited = try store.current()
        var restricted = Listing(limited)
        let brief = Entry(id: Entry.ID(key: "a", kind: .object, version: nil), bytes: 0, storage: "private")
        try restricted.append(LocationPage(lease: limited, cursor: nil, next: nil, truncated: false, entries: [brief]))
        panel.display(restored.right, restricted)
        check(!panel.detail.stringValue.contains("private") && panel.copy.isHidden && panel.remove.isHidden, "rights")
        print("TF02 TF15 · native panels, tabs, versions, buckets, prefix, rights, collisions OK")
    }

    @MainActor
    static func prefixCollision() throws {
        let source = try QualificationStore(location(.local), parent: root)
        let destination = Location(account: location(.minio).account, bucket: "test", prefix: "dir/")
        let target = try QualificationStore(destination, parent: root)
        let file = source.root.appendingPathComponent("seed")
        let payload = Data("original".utf8)
        try payload.write(to: file)
        let id = Entry.ID(key: "item", kind: .file, version: "local")
        source.entries[id] = .init(entry: Entry(id: id, bytes: UInt64(payload.count)), url: file)
        let list = try host.browse(source)
        _ = try host.copy(id, in: list, from: source, to: target, target: host.browse(target), readBackApproved: true)
        let existing = try host.browse(target)
        check(existing.rows[0].id.key == "dir/item", "implicit prefix")
        let workspace = LocationWorkspace(Panels(left: Tabs(items: [source.location], index: 0),
                                                 right: Tabs(items: [destination], index: 0)))
        workspace.display(list, onRight: false)
        workspace.display(existing, onRight: true)
        var requests = 0
        workspace.submit = { listing, selected, result, choice in
            requests += 1
            _ = try! host.copy(selected, in: listing, from: source, to: target, target: result,
                               choice: choice, readBackApproved: true)
        }
        for invalid in ["other", "dir/", "dir/item"] {
            workspace.chooseName = { _, _ in invalid }
            workspace.transfer.performClick(nil)
            try held(.mapping) {
                _ = try host.copy(id, in: list, from: source, to: target, target: existing,
                                  choice: invalid, readBackApproved: true)
            }
        }
        check(requests == 0, "invalid key reached worker")
        workspace.chooseName = { _, _ in "dir/new" }
        workspace.transfer.performClick(nil)
        check(requests == 1 && target.entries.count == 2, "collision decision")
        for blob in target.entries.values {
            check(["dir/item", "dir/new"].contains(blob.entry.id.key.text), "doubled prefix")
            try check(Data(contentsOf: blob.url) == payload, "copy content")
        }
        print("TF15 panel to worker · prefix collision, no escape or overwrite OK")
    }

    @MainActor
    static func bothDirections() throws {
        let local = try QualificationStore(location(.local), parent: root)
        let remote = try QualificationStore(location(.minio), parent: root)
        let workspace = LocationWorkspace(Panels(left: Tabs(items: [local.location], index: 0),
                                                 right: Tabs(items: [remote.location], index: 0)))
        for (store, name) in [(local, "local-seed"), (remote, "remote-seed")] {
            let payload = Data(name.utf8)
            let url = store.root.appendingPathComponent(name)
            try payload.write(to: url)
            let id = Entry.ID(key: Name(name), kind: store === local ? .file : .object, version: "1")
            store.entries[id] = .init(entry: Entry(id: id, bytes: UInt64(payload.count)), url: url)
        }
        var copies = 0
        workspace.requestName = true
        workspace.submit = { list, id, target, choice in
            let upload = list.lease.location == local.location
            let source = upload ? local : remote
            let destination = upload ? remote : local
            check(target.lease.location == destination.location, "wrong destination account")
            _ = try! host.copy(id, in: list, from: source, to: destination, target: target,
                               choice: choice, readBackApproved: true)
            copies += 1
        }
        func refresh() throws {
            for onRight in [false, true] {
                let side = onRight ? workspace.panels.right : workspace.panels.left
                let store = side.current == local.location ? local : remote
                let listing = try host.browse(store)
                workspace.display(listing, onRight: onRight)
                let panel = onRight ? workspace.right : workspace.left
                let seed = store === local ? "local-seed" : "remote-seed"
                panel.restoreSelection(listing.rows.firstIndex { $0.id.key == Name(seed) }!)
            }
        }
        func send(_ source: QualificationStore, _ destination: QualificationStore, _ name: String) throws {
            let before = copies
            let fromRight = workspace.panels.right.current == source.location
            check(workspace.panels.fromRight == fromRight && workspace.transfer.isEnabled &&
                  workspace.transfer.title == (fromRight ? "← Salin" : "Salin →"), "wrong arrow")
            workspace.chooseName = { _, _ in name }
            workspace.transfer.performClick(nil)
            check(copies == before + 1, "exactly one transfer")
            let output = destination.entries.values.first { $0.entry.id.key == Name(name) }!
            let expected = source === local ? "local-seed" : "remote-seed"
            try check(Data(contentsOf: output.url) == Data(expected.utf8), "wrong source after direction change")
            try refresh()
        }
        try refresh()
        try send(local, remote, "a-upload")
        workspace.reverse.performClick(nil)
        check(copies == 1 && workspace.panels.left.current == local.location, "reverse caused an effect")
        try send(remote, local, "a-download")
        workspace.exchange.performClick(nil)
        check(copies == 2 && workspace.panels.left.current == remote.location, "swap caused an effect")
        try send(remote, local, "b-download")
        workspace.reverse.performClick(nil)
        check(copies == 3, "reverse after swap caused an effect")
        try send(local, remote, "b-upload")
        let saved = try JSONEncoder().encode(workspace.panels)
        let restored = try Panels.restore(saved) { [local.location, remote.location].contains($0) }
        let reopened = LocationWorkspace(restored)
        check(reopened.panels.fromRight && reopened.transfer.title == "← Salin" &&
              !reopened.transfer.isEnabled && copies == 4, "restored direction or automatic replay")
        remote.rights.remove(.write)
        try refresh()
        check(!workspace.transfer.isEnabled, "write denied")
        workspace.reverse.performClick(nil)
        check(workspace.transfer.isEnabled && copies == 4, "read-only source")
        print("TF02 TF06 · one workspace, four verified copies, reverse, swap, restore and permissions OK")
    }

    static func transfer(_ kind: Provider, _ bytes: UInt64) throws {
        let parent = root.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: parent) }
        let local = try QualificationStore(location(.local), parent: parent)
        let remote = try QualificationStore(location(kind), parent: parent)
        let back = try QualificationStore(location(.local), parent: parent)
        let file = parent.appendingPathComponent("seed")
        try Data("synthetic".utf8).write(to: file)
        let handle = try FileHandle(forWritingTo: file)
        try handle.seek(toOffset: bytes - 4)
        try handle.write(contentsOf: Data("tail".utf8))
        try handle.close()
        let id = Entry.ID(key: "item", kind: .file, version: "v1")
        local.entries[id] = .init(entry: Entry(id: id, bytes: bytes), url: file)
        let list = try host.browse(local)
        func send(_ stop: () -> Bool = { false }) throws -> UInt64 {
            try host.copy(id, in: list, from: local, to: remote, target: host.browse(remote),
                          readBackApproved: true, cancelled: stop)
        }
        remote.rights.remove(.write)
        try held(.denied) { _ = try send() }
        remote.rights.insert(.write)
        var ticks = 0
        try held(.cancelled) { _ = try send { ticks += 1; return ticks == 3 } }
        ticks = 0
        try held(.stale) { _ = try send {
            ticks += 1
            if ticks == 3 { remote.online = false }
            return false
        } }
        remote.online = true
        remote.session = UUID()
        try check(FileManager.default.contentsOfDirectory(atPath: remote.root.path).isEmpty, "leaked part")
        try check(send() == bytes, "upload")
        let result = try host.browse(remote)
        let key = result.rows[0].id
        let target = try host.browse(back)
        try check(host.copy(key, in: result, from: remote, to: back, target: target,
                            readBackApproved: true) == bytes, "download")
        let compare = Process()
        compare.executableURL = URL(fileURLWithPath: "/usr/bin/cmp")
        compare.arguments = [file.path, back.entries.values.first!.url.path]
        try compare.run()
        compare.waitUntilExit()
        check(compare.terminationStatus == 0, "content")
        if kind.cloud {
            let second = try QualificationStore(location(.gcs, "other"), parent: parent)
            try held(.denied) {
                _ = try host.copy(key, in: result, from: remote, to: second,
                                  target: host.browse(second), readBackApproved: true)
            }
            if bytes < 1 << 32 {
                _ = try host.copy(key, in: result, from: remote, to: remote, target: result,
                                  choice: "new", readBackApproved: true)
                check(remote.entries.count == 2 && remote.entries[key] != nil, "rename removed original")
            }
            let ours = UploadID(location: remote.location, key: "item", upload: "ours")
            let foreign = UploadID(location: remote.location, key: "item", upload: "foreign")
            remote.uploads = [ours, foreign]
            host.started(ours)
            try held(.denied) { try host.clean(foreign, on: remote) }
            try host.clean(ours, on: remote)
            check(remote.uploads == [foreign], "foreign session")
            host.started(ours)
            host.completing(ours)
            try held(.denied) { try host.clean(ours, on: remote) }
            remote.entries.removeValue(forKey: key)
            try held(.stale) { _ = try host.copy(key, in: result, from: remote, to: back,
                                                  target: target, readBackApproved: true) }
        }
        if bytes < 1 << 32 {
            let backList = try host.browse(back)
            let copied = backList.rows[0].id
            try held(.denied) { try host.remove(copied, in: backList, on: back, confirmed: .unknown) }
            try held(.denied) { try host.remove(copied, in: backList, on: back, confirmed: .retained) }
            back.loseReply = true
            try held(.reconcile) { try host.remove(copied, in: backList, on: back, confirmed: .permanent) }
            try held(.denied) { try host.remove(copied, in: backList, on: back, confirmed: .permanent) }
            let aborting = try QualificationStore(location(.minio), parent: parent)
            let upload = UploadID(location: aborting.location, key: "part", upload: "owned")
            host.started(upload)
            aborting.uploads.insert(upload)
            aborting.loseReply = true
            try held(.reconcile) { try host.clean(upload, on: aborting) }
            try held(.denied) { try host.clean(upload, on: aborting) }
            let ambiguous = try QualificationStore(location(kind), parent: parent)
            ambiguous.loseReply = true
            let empty = try host.browse(ambiguous)
            try held(.reconcile) { _ = try host.copy(id, in: list, from: local, to: ambiguous,
                                                     target: empty, readBackApproved: true) }
            try held(.denied) { _ = try host.copy(id, in: list, from: local, to: ambiguous,
                                                  target: empty, readBackApproved: true) }
            check(ambiguous.entries.count == 1, "duplicate publication")
        }
        print("TF06 fixture", kind.rawValue, bytes, "two directions cmp OK")
        fflush(stdout)
    }

    @MainActor
    static func main() throws {
        try panels()
        try prefixCollision()
        try bothDirections()
        for provider in Provider.allCases {
            try transfer(provider, 1048593)
            if CommandLine.arguments.contains("--large") { try transfer(provider, (1 << 32) + 17) }
        }
    }
}
