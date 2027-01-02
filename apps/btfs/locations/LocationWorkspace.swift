import AppKit

// Panel restoration creates no worker commands. The owner runs returned
// requests on its serial worker, then supplies a fresh listing to display.
@MainActor
final class LocationWorkspace: NSObject {
    let left = LocationPanel(), right = LocationPanel()
    let view = NSStackView()
    let exchange = NSButton(title: "Tukar panel", target: nil, action: nil)
    let reverse = NSButton(title: "Balik arah", target: nil, action: nil)
    let transfer = NSButton(title: "Salin →", target: nil, action: nil)
    let status = NSTextField(wrappingLabelWithString: "")
    private(set) var panels: Panels
    var browse: ((Location, Bool) -> Void)?
    var submit: ((Listing, Entry.ID, Listing, String?) -> Void)?
    var confirmRemoval: ((Listing, Entry.ID, Impact) -> Void)?
    var requestName = false
    var chooseName: ((Entry, String) -> String?)?

    init(_ restored: Panels) {
        panels = restored
        super.init()
        view.orientation = .vertical
        view.addArrangedSubview(NSStackView(views: [left.view, right.view]))
        view.addArrangedSubview(NSStackView(views: [exchange, reverse, transfer, status]))
        exchange.target = self
        exchange.action = #selector(swap)
        reverse.target = self
        reverse.action = #selector(reverseDirection)
        transfer.target = self
        transfer.action = #selector(send)
        for panel in [left, right] {
            panel.open = { [weak self, weak panel] location in
                guard let self, let panel else { return }
                let second = panel === self.right
                var tabs = second ? self.panels.right : self.panels.left
                if let index = tabs.items.firstIndex(of: location) { tabs.index = index }
                else { tabs.items[tabs.index] = location }
                if second { self.panels.right = tabs } else { self.panels.left = tabs }
                panel.display(tabs, nil)
                self.update()
                self.browse?(location, second)
            }
            panel.requestCopy = { [weak self] listing, id in
                guard let self, let row = listing.rows.first(where: { $0.id == id }),
                      let name = self.chooseName?(row, "Salin ke key baru") else { return }
                guard (try? listing.destination(row, in: listing, choice: name)) != nil else { return }
                self.submit?(listing, id, listing, name)
            }
            panel.requestRemove = { [weak self] list, id, impact in self?.confirmRemoval?(list, id, impact) }
        }
        left.display(panels.left, nil)
        right.display(panels.right, nil)
        update()
    }

    func display(_ result: Listing, onRight: Bool) {
        let tabs = onRight ? panels.right : panels.left
        guard tabs.current == result.lease.location else { return }
        (onRight ? right : left).display(tabs, result)
        update()
    }

    @objc private func reverseDirection() {
        panels.fromRight.toggle()
        update()
    }

    @objc private func swap() {
        let a = left.listing, b = right.listing
        let aIndex = left.objects.indexOfSelectedItem, bIndex = right.objects.indexOfSelectedItem
        panels.swap()
        left.display(panels.left, b)
        right.display(panels.right, a)
        left.restoreSelection(bIndex)
        right.restoreSelection(aIndex)
        update()
    }

    private func update() {
        transfer.title = panels.fromRight ? "← Salin" : "Salin →"
        let a = panels.fromRight ? right : left
        let b = panels.fromRight ? left : right
        let local = [panels.left, panels.right].contains { $0.current.account.provider == .local }
        status.stringValue = local ? "" : "Dua remote hanya untuk penelusuran"
        transfer.isEnabled = local && a.listing?.lease.rights.contains(.read) == true &&
            b.listing?.lease.rights.isSuperset(of: [.write, .read]) == true
    }

    @objc private func send() {
        let from = panels.fromRight ? right : left
        let to = panels.fromRight ? left : right
        guard transfer.isEnabled, let list = from.listing, let target = to.listing,
              list.rows.indices.contains(from.objects.indexOfSelectedItem) else { return }
        let row = list.rows[from.objects.indexOfSelectedItem]
        guard row.leaf else { return }
        var choice: String?
        if requestName || (try? list.destination(row, in: target, choice: nil)) == nil {
            guard let name = chooseName?(row, "Pilih nama tujuan"),
                  (try? list.destination(row, in: target, choice: name)) != nil else { return }
            choice = name
        }
        submit?(list, row.id, target, choice)
    }
}

#if BTFS_S3 || BTFS_GCS || BTFS_VOLUME || BTFS_SERVER
// Drive the same selection and mapping controls as the qualification window.
// No adapter is invoked until the button yields a reviewed, exact identity.
@MainActor
func selectedForDownload(_ list: Listing, key: Name, localName: String) throws -> (id: Entry.ID, name: String) {
    let local = Location(account: Account(provider: .local, profile: UUID(), revision: 1, alias: "local"),
                         bucket: "", prefix: "")
    let grant = Lease(location: local, session: UUID(), rights: [.list, .read, .write],
                      expires: Date().addingTimeInterval(60), production: false)
    return try selectedForCopy(list, key: key, grant: grant, name: localName)
}

@MainActor
func selectedForUpload(_ source: URL, remote: Lease, key: Name) throws -> (url: URL, key: Name) {
    try remote.check(.write)
    let folder = source.deletingLastPathComponent()
    let name = Name(source.lastPathComponent)
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    guard names.contains(where: { Name($0) == name }),
          try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]).isRegularFile == true,
          try source.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false
        else { throw LocationError.stale }
    let local = Location(account: Account(provider: .local, profile: UUID(), revision: 1, alias: "local"),
                         bucket: "", prefix: "")
    let grant = Lease(location: local, session: UUID(), rights: [.list, .read],
                      expires: Date().addingTimeInterval(60), production: false)
    var list = Listing(grant)
    let row = Entry(id: Entry.ID(key: name, kind: .file, version: nil),
                    bytes: UInt64(try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0))
    try list.append(LocationPage(lease: grant, cursor: nil, next: nil, truncated: false, entries: [row]))
    let choice = try selectedForCopy(list, key: name, grant: remote, name: key.text)
    return (folder.appendingPathComponent(choice.id.key.text), Name(choice.name))
}

@MainActor
private func selectedForCopy(_ list: Listing, key: Name, grant: Lease, name: String) throws -> (id: Entry.ID, name: String) {
    _ = NSApplication.shared
    let tabs = Panels(left: Tabs(items: [list.lease.location], index: 0),
                      right: Tabs(items: [grant.location], index: 0))
    let workspace = LocationWorkspace(tabs)
    // The probe targets a private part or a conditional create. Publication
    // still requires the native adapter's exclusive operation.
    var target = Listing(grant)
    try target.append(LocationPage(lease: grant, cursor: nil, next: nil, truncated: false, entries: []))
    workspace.display(list, onRight: false)
    workspace.display(target, onRight: true)
    let matches = list.rows.indices.filter { list.rows[$0].id.key == key && list.rows[$0].leaf }
    guard matches.count == 1 else { throw LocationError.partial }
    workspace.left.objects.selectItem(at: matches[0])
    workspace.left.objects.sendAction(workspace.left.objects.action, to: workspace.left.objects.target)
    var selected: (id: Entry.ID, name: String)?
    workspace.requestName = true
    workspace.chooseName = { _, _ in name }
    workspace.submit = { source, id, destination, choice in
        if source.lease == list.lease && destination.lease == grant, let choice { selected = (id, choice) }
    }
    guard workspace.transfer.isEnabled else { throw LocationError.denied }
    workspace.transfer.performClick(nil)
    guard let selected, selected.id.key == key, Name(selected.name) == Name(name) else { throw LocationError.denied }
    return selected
}

@MainActor
func selectedFileUpload(_ provider: Provider, source: URL, part: Name, revision: UInt64) throws {
    let account = Account(provider: provider, profile: UUID(), revision: revision, alias: "synthetic")
    let location = Location(account: account, bucket: "", prefix: "")
    let lease = Lease(location: location, session: UUID(), rights: [.list, .read, .write],
                      expires: Date().addingTimeInterval(60), production: false)
    let choice = try selectedForUpload(source, remote: lease, key: part)
    guard Name(choice.url.path) == Name(source.path), choice.key == part else { throw LocationError.stale }
}

@MainActor
func selectFile(_ provider: Provider, names: [String], name: String, revision: UInt64) throws -> Name {
    let account = Account(provider: provider, profile: UUID(), revision: revision, alias: "synthetic")
    let location = Location(account: account, bucket: "", prefix: "")
    let grant = Lease(location: location, session: UUID(), rights: [.list, .read],
                      expires: Date().addingTimeInterval(60), production: false)
    var list = Listing(grant)
    let rows = names.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.map {
        Entry(id: Entry.ID(key: Name($0), kind: .file, version: nil), bytes: 0, sizeKnown: false)
    }
    try list.append(LocationPage(lease: grant, cursor: nil, next: nil, truncated: false, entries: rows))
    return try selectedForDownload(list, key: Name(name), localName: "part").id.key
}
#endif

#if BTFS_SERVER
// The C worker calls this on the qualification process's main thread after
// a completed LIST. Keep names separate so delimiters cannot forge a row.
@_cdecl("btfs_select_server_file")
@MainActor
public func selectServerFile(_ kind: Int32, _ names: UnsafePointer<UnsafePointer<CChar>?>,
                      _ count: Int32, _ expected: UnsafePointer<CChar>, _ revision: UInt64) -> Int32 {
    let providers: [Int32: Provider] = [1: .ftp, 2: .ftps, 3: .sftp]
    guard let provider = providers[kind], let name = String(validatingUTF8: expected) else { return 0 }
    if count == 0 {
        do {
            try selectedFileUpload(provider, source: URL(fileURLWithPath: "source"), part: Name(name), revision: revision)
            return 1
        } catch { return 0 }
    }
    guard count > 0 else { return 0 }
    let rows = UnsafeBufferPointer(start: names, count: Int(count)).compactMap { pointer in
        pointer.flatMap { String(validatingUTF8: $0) }
    }
    guard rows.count == Int(count),
          let selected = try? selectFile(provider, names: rows, name: name, revision: revision),
          selected == Name(name) else { return 0 }
    return 1
}
#endif
