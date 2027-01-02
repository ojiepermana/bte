import AppKit

// Qualification surface. The production package registers no remote accounts.
@MainActor
final class LocationPanel: NSObject {
    let view = NSStackView()
    let accounts = NSPopUpButton()
    let objects = NSPopUpButton()
    let detail = NSTextField(wrappingLabelWithString: "")
    let copy = NSButton(title: "Salin ke key baru", target: nil, action: nil)
    let remove = NSButton(title: "Hapus…", target: nil, action: nil)
    let enter = NSButton(title: "Buka", target: nil, action: nil)
    private(set) var listing: Listing?
    var open: ((Location) -> Void)?
    var requestCopy: ((Listing, Entry.ID) -> Void)?
    var requestRemove: ((Listing, Entry.ID, Impact) -> Void)?
    private var tabs: Tabs?

    override init() {
        super.init()
        view.orientation = .vertical
        for item in [accounts, objects, detail, enter, copy, remove] as [NSView] {
            view.addArrangedSubview(item)
        }
        for control in [accounts, objects, enter, copy, remove] as [NSControl] { control.target = self }
        accounts.action = #selector(switchTab)
        objects.action = #selector(select)
        enter.action = #selector(navigate)
        copy.action = #selector(copyKey)
        remove.action = #selector(deleteKey)
        select()
    }

    func display(_ tabs: Tabs, _ result: Listing?) {
        self.tabs = tabs
        accounts.removeAllItems()
        for (i, location) in tabs.items.enumerated() {
            accounts.addItem(withTitle: "\(i + 1) · \(location.account.provider.rawValue) · \(location.account.alias.text) · \(location.bucket.text)/\(location.prefix.text)")
        }
        accounts.selectItem(at: tabs.index)
        objects.removeAllItems()
        listing = nil
        if let result, result.complete, result.lease.location == tabs.current,
           result.lease.expires > Date(), !result.lease.production {
            listing = result
            for (i, row) in result.rows.enumerated() {
                objects.addItem(withTitle: "\(i + 1) · \(row.id.kind.rawValue) · \(row.id.key.text)")
            }
        }
        select()
    }

    func restoreSelection(_ index: Int) {
        guard listing?.rows.indices.contains(index) == true else { return }
        objects.selectItem(at: index)
        select()
    }

    private var selected: Entry? {
        guard let list = listing, list.lease.expires > Date(),
              list.rows.indices.contains(objects.indexOfSelectedItem) else { return nil }
        return list.rows[objects.indexOfSelectedItem]
    }

    @objc private func switchTab() {
        guard let tabs, tabs.items.indices.contains(accounts.indexOfSelectedItem) else { return }
        let next = tabs.items[accounts.indexOfSelectedItem]
        listing = nil
        objects.removeAllItems()
        select()
        open?(next)
    }

    @objc private func select() {
        copy.isHidden = true
        remove.isHidden = true
        enter.isHidden = true
        detail.stringValue = "Daftar tidak tersedia"
        guard let row = selected, let list = listing else { return }
        enter.isHidden = row.leaf
        detail.stringValue = row.id.key.text
        guard row.leaf else { return }
        let rights = list.lease.rights
        var fields = [row.sizeKnown ? "\(row.bytes) byte" : "Ukuran tidak tersedia", row.impact.rawValue]
        if let version = row.id.version { fields.append("Versi \(version.text)") }
        fields += [row.type, row.modified, row.checksum, row.storage].compactMap { $0 }
        fields += row.metadata.keys.sorted().map { "\($0) = \(row.metadata[$0]!)" }
        if (try? list.mapping(row, occupied: [])) == nil { fields.append("Pilih nama lokal lain") }
        detail.stringValue = fields.joined(separator: "\n")
        copy.isHidden = !list.lease.location.account.provider.cloud || !rights.isSuperset(of: [.read, .write])
        remove.isHidden = !rights.contains(.remove) || row.id.version?.text.isEmpty != false ||
            ![Impact.marker, .permanent].contains(row.impact)
    }

    @objc private func navigate() {
        guard let row = selected, !row.leaf, let here = listing?.lease.location else { return }
        open?(Location(account: here.account, bucket: row.id.kind == .bucket ? row.id.key : here.bucket,
                       prefix: row.id.kind == .bucket ? "" : row.id.key))
    }

    @objc private func copyKey() {
        guard !copy.isHidden, let listing, let row = selected else { return }
        requestCopy?(listing, row.id)
    }

    @objc private func deleteKey() {
        guard !remove.isHidden, let listing, let row = selected else { return }
        requestRemove?(listing, row.id, row.impact)
    }
}
