#if BTE_LOCAL_QUALIFICATION && BTFS_TRANSFER
import AppKit

// UI emits commands to the serial worker. Only the reviewed proposal may
// be accepted. A changed selection always requires a new preview.
@MainActor
final class TransferPanel: NSObject {
    let view = NSStackView()
    let mode = NSPopUpButton()
    let duration = NSComboBox()
    let summary = NSTextField(wrappingLabelWithString: "")
    let reason = NSTextField(wrappingLabelWithString: "")
    let review = NSButton(title: "Tinjau pilihan", target: nil, action: nil)
    let accept = NSButton(title: "Kirim pilihan", target: nil, action: nil)
    let results = NSStackView()
    let sources, destinations: [NSButton]
    private let entries: [Entry.ID]
    private var proposal: TransferPlan?
    var preview: ((Set<Entry.ID>, [Int], SourcePlan.Mode, UInt64) throws -> TransferPlan)?
    var submit: ((TransferPlan) -> Void)?
    var route: ((Int, Int, TransferWorker.Phase) -> Void)?
    var decide: ((Int, TransferWorker.Decision) -> Void)?
    private var actions = [ObjectIdentifier: () -> Void]()

    init(inventory: Listing, targets: [Listing], exclusive: Bool) {
        entries = inventory.rows.map(\.id)
        sources = entries.map { NSButton(checkboxWithTitle: $0.key.text, target: nil, action: nil) }
        destinations = targets.map {
            let location = $0.lease.location
            return NSButton(checkboxWithTitle: "\(location.account.alias.text) / \(location.bucket.text) / \(location.prefix.text)",
                            target: nil, action: nil)
        }
        super.init()
        view.orientation = .vertical
        results.orientation = .vertical
        mode.addItem(withTitle: "Salin")
        if exclusive && inventory.lease.location.account.provider == .local && inventory.lease.rights.contains(.remove) {
            mode.addItems(withTitles: ["Pindahkan", "Salin dengan retensi"])
        } else {
            reason.stringValue = "Hanya Salin. Perlu izin hapus dan kendali eksklusif atas revisi sumber."
        }
        duration.addItems(withObjectValues: ["3600", "86400", "604800"])
        duration.stringValue = "3600"
        duration.placeholderString = "Detik khusus"
        duration.setAccessibilityLabel("Retensi dalam detik")
        for control in sources + destinations + [review, accept] {
            control.target = self
            control.action = #selector(change(_:))
        }
        for control in [mode as NSControl, duration] {
            control.target = self
            control.action = #selector(change(_:))
        }
        view.addArrangedSubview(NSTextField(labelWithString: "File dan folder"))
        sources.forEach(view.addArrangedSubview)
        view.addArrangedSubview(NSTextField(labelWithString: "Tujuan wajib"))
        destinations.forEach(view.addArrangedSubview)
        view.addArrangedSubview(NSStackView(views: [mode, NSTextField(labelWithString: "Retensi (detik)"), duration]))
        [reason, review, summary, accept, results].forEach(view.addArrangedSubview)
        accept.isEnabled = false
        duration.isEnabled = false
    }

    private var retentionMilliseconds: UInt64? {
        guard let seconds = UInt64(duration.stringValue), seconds > 0 else { return nil }
        let (value, overflow) = seconds.multipliedReportingOverflow(by: 1000)
        return overflow ? nil : value
    }

    @objc private func change(_ sender: NSControl) {
        let prior = proposal
        proposal = nil
        accept.isEnabled = false
        duration.isEnabled = mode.indexOfSelectedItem == 2
        summary.stringValue = ""
        if sender === accept, let prior {
            guard prior.mode != .retain || retentionMilliseconds == prior.duration else { return }
            submit?(prior)
        } else if sender === review {
            let ids = Set(sources.indices.filter { sources[$0].state == .on }.map { entries[$0] })
            let indices = destinations.indices.filter { destinations[$0].state == .on }
            let selected: SourcePlan.Mode = duration.isEnabled ? .retain : (mode.indexOfSelectedItem == 1 ? .move : .copy)
            let milliseconds = duration.isEnabled ? retentionMilliseconds ?? 0 : 0
            guard let plan = try? preview?(ids, indices, selected, milliseconds) else {
                summary.stringValue = "Tinjau pilihan, nama, izin dan revisi sumber."
                return
            }
            proposal = plan
            summary.stringValue = "\(plan.files.count) file · \(plan.bytes) byte · kirim \(plan.deliveryBytes) byte\n" +
                plan.files.flatMap { file in file.targets.map {
                    "\(file.relative) → \($0.location.account.alias.text) / \($0.key.text)"
                }}.joined(separator: "\n")
            accept.isEnabled = true
        }
    }

    @objc private func invoke(_ sender: NSButton) {
        actions[ObjectIdentifier(sender)]?()
    }

    func display(_ plan: TransferPlan, rows: [(SourceRecord, [TransferWorker.Phase])]) {
        actions.removeAll()
        for item in results.arrangedSubviews { item.removeFromSuperview() }
        func button(_ title: String, action: @escaping () -> Void) {
            let item = NSButton(title: title, target: self, action: #selector(invoke(_:)))
            actions[ObjectIdentifier(item)] = action
            results.addArrangedSubview(item)
        }
        for (i, (row, phases)) in rows.enumerated() {
            let file = plan.files[i]
            let count = phases.filter { $0 == .verified }.count
            let label = "\(file.relative) · \(count) dari \(phases.count) · \(row.state) \(row.decision)"
            results.addArrangedSubview(NSTextField(labelWithString: label))
            for (j, phase) in phases.enumerated() {
                let target = file.targets[j]
                let title = "\(target.location.account.alias.text) / \(target.key.text) · \(phase.rawValue)"
                if phase == .verified { results.addArrangedSubview(NSTextField(labelWithString: title)) }
                else { button(title) { [weak self] in self?.route?(i, j, phase) } }
            }
            if plan.mode == .copy && row.state == "open" && count == phases.count {
                button("Lepaskan komitmen Salin dan simpan sumber") { [weak self] in self?.decide?(i, .releaseCopy) }
            }
            guard plan.mode != .copy, ["open", "failed", "intent"].contains(row.state) else { continue }
            if plan.mode == .retain {
                button("Batalkan penghapusan") { [weak self] in self?.decide?(i, .cancelRetention) }
            }
            if row.state != "open" {
                button("Ulangi penghapusan") { [weak self] in self?.decide?(i, .retryDeletion) }
            } else if count == phases.count {
                button("Periksa syarat penghapusan") { [weak self] in self?.decide?(i, .evaluate) }
            }
        }
    }
}
#endif
