import Cocoa

typealias AddressContext = (usage: [String: Int], locations: [String: String], names: [String: String])

final class AddressBookWindow: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    static let shared = AddressBookWindow()

    private struct Row {
        let key: String
        let name: String
        let address: String
        let verified: Bool
        let visits: Int
        let isMissing: Bool
        let place: String
    }

    private var window: NSWindow?
    private let table = NSTableView()
    private let search = NSSearchField()
    private let status = NSTextField(labelWithString: "")
    private let quickName = NSTextField()
    private let quickAddress = NSTextField()
    private let quickAddButton = NSButton(title: "Add", target: nil, action: nil)
    private let pasteButton = NSButton(title: "Paste List\u{2026}", target: nil, action: nil)
    private let bulkButton = NSButton(title: "Set Address\u{2026}", target: nil, action: nil)
    private let lookupButton = NSButton(title: "Look Up", target: nil, action: nil)
    private let deleteButton = NSButton(title: "Delete", target: nil, action: nil)
    private let findMissingButton = NSButton(title: "Find Missing\u{2026}", target: nil, action: nil)
    private let importButton = NSButton(title: "Import\u{2026}", target: nil, action: nil)
    private let exportButton = NSButton(title: "Export\u{2026}", target: nil, action: nil)

    private var context: (() -> AddressContext)?
    private var allRows = [Row]()
    private var rows = [Row]()
    private var internalChange = false
    private var finding = false
    private var stopRequested = false

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(bookChanged),
                                               name: AddressBook.didChange, object: nil)
    }

    // MARK: Show

    func show(context: @escaping () -> AddressContext) {
        self.context = context
        if window == nil { build() }
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func build() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 840, height: 600),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: false)
        w.title = "Address Book"
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 780, height: 440)
        guard let content = w.contentView else { return }

        search.placeholderString = "Search facility or address"
        search.sendsSearchStringImmediately = true
        search.target = self
        search.action = #selector(searchChanged)

        quickName.placeholderString = "Facility name (as it appears in your records)"
        quickName.target = self
        quickName.action = #selector(quickNameEntered)
        quickAddress.placeholderString = "Street address, city, state ZIP"
        quickAddress.target = self
        quickAddress.action = #selector(quickAddTapped)

        for b in [quickAddButton, pasteButton, bulkButton, lookupButton, deleteButton,
                  findMissingButton, importButton, exportButton] {
            b.bezelStyle = .rounded
            b.target = self
        }
        quickAddButton.action = #selector(quickAddTapped)
        pasteButton.action = #selector(pasteTapped)
        bulkButton.action = #selector(bulkTapped)
        lookupButton.action = #selector(lookupTapped)
        deleteButton.action = #selector(deleteTapped)
        findMissingButton.action = #selector(findMissingTapped)
        importButton.action = #selector(importTapped)
        exportButton.action = #selector(exportTapped)
        lookupButton.image = Glyph.image(.wand, size: 14, color: Theme.accent)
        lookupButton.imagePosition = .imageLeft

        status.font = NSFont.systemFont(ofSize: 11)
        status.textColor = Theme.secondaryText

        let specs: [(String, String, CGFloat, CGFloat)] = [
            ("verified", "\u{2713}", 52, 52),
            ("name", "Facility", 270, 140),
            ("address", "Address", 350, 160),
            ("visits", "Visits", 64, 56)
        ]
        for (id, title, width, minW) in specs {
            let c = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(rawValue: id))
            c.title = title
            c.width = width
            c.minWidth = minW
            table.addTableColumn(c)
        }
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 34
        table.allowsMultipleSelection = true
        table.usesAlternatingRowBackgroundColors = true
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let views: [NSView] = [search, quickName, quickAddress, quickAddButton, pasteButton, bulkButton,
                               lookupButton, deleteButton, findMissingButton, importButton, exportButton,
                               scroll, status]
        for v in views {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            search.topAnchor.constraint(equalTo: content.topAnchor, constant: 14),
            search.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            search.widthAnchor.constraint(equalToConstant: 260),
            exportButton.centerYAnchor.constraint(equalTo: search.centerYAnchor),
            exportButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            importButton.centerYAnchor.constraint(equalTo: search.centerYAnchor),
            importButton.trailingAnchor.constraint(equalTo: exportButton.leadingAnchor, constant: -8),

            quickName.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 12),
            quickName.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            quickName.widthAnchor.constraint(equalToConstant: 280),
            quickAddress.centerYAnchor.constraint(equalTo: quickName.centerYAnchor),
            quickAddress.leadingAnchor.constraint(equalTo: quickName.trailingAnchor, constant: 8),
            quickAddress.trailingAnchor.constraint(equalTo: quickAddButton.leadingAnchor, constant: -8),
            quickAddButton.centerYAnchor.constraint(equalTo: quickName.centerYAnchor),
            quickAddButton.trailingAnchor.constraint(equalTo: pasteButton.leadingAnchor, constant: -8),
            pasteButton.centerYAnchor.constraint(equalTo: quickName.centerYAnchor),
            pasteButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),

            bulkButton.topAnchor.constraint(equalTo: quickName.bottomAnchor, constant: 12),
            bulkButton.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            lookupButton.centerYAnchor.constraint(equalTo: bulkButton.centerYAnchor),
            lookupButton.leadingAnchor.constraint(equalTo: bulkButton.trailingAnchor, constant: 8),
            deleteButton.centerYAnchor.constraint(equalTo: bulkButton.centerYAnchor),
            deleteButton.leadingAnchor.constraint(equalTo: lookupButton.trailingAnchor, constant: 8),
            findMissingButton.centerYAnchor.constraint(equalTo: bulkButton.centerYAnchor),
            findMissingButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),

            scroll.topAnchor.constraint(equalTo: bulkButton.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            scroll.bottomAnchor.constraint(equalTo: status.topAnchor, constant: -8),

            status.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            status.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12)
        ])
        w.center()
        window = w
    }

    // MARK: Data

    private func refresh() {
        let empty: AddressContext = ([:], [:], [:])
        let ctx = context?() ?? empty
        let book = AddressBook.shared

        let selectedKeys = Set(table.selectedRowIndexes.compactMap { $0 < rows.count ? rows[$0].key : nil })

        var list = [Row]()
        var seen = Set<String>()
        for e in book.entries {
            seen.insert(e.key)
            list.append(Row(key: e.key, name: e.name, address: e.address, verified: e.verified,
                            visits: ctx.usage[e.key] ?? 0, isMissing: false,
                            place: ctx.locations[e.key] ?? book.location(forKey: e.key)))
        }
        for (k, visits) in ctx.usage where !seen.contains(k) {
            list.append(Row(key: k, name: ctx.names[k] ?? k.capitalized, address: "", verified: false,
                            visits: visits, isMissing: true, place: ctx.locations[k] ?? ""))
        }
        list.sort { a, b in
            let au = a.visits > 0
            let bu = b.visits > 0
            if au != bu { return au }
            if a.isMissing != b.isMissing { return a.isMissing }
            return a.name.lowercased() < b.name.lowercased()
        }
        allRows = list

        let q = search.stringValue.trimmingCharacters(in: .whitespaces).lowercased()
        rows = q.isEmpty ? list : list.filter {
            $0.name.lowercased().contains(q) || $0.address.lowercased().contains(q)
        }
        table.reloadData()

        var idx = IndexSet()
        for (i, r) in rows.enumerated() where selectedKeys.contains(r.key) { idx.insert(i) }
        table.selectRowIndexes(idx, byExtendingSelection: false)

        let saved = list.filter { !$0.isMissing }.count
        let missing = list.filter { $0.isMissing }.count
        status.stringValue = "\(rows.count) shown  \u{2022}  \(saved) saved  \u{2022}  \(missing) without an address in the loaded file"
        updateButtons()
    }

    private func selectedRows() -> [Row] {
        return table.selectedRowIndexes.compactMap { $0 < rows.count ? rows[$0] : nil }
    }

    private func updateButtons() {
        let sel = selectedRows()
        bulkButton.isEnabled = !sel.isEmpty
        lookupButton.isEnabled = sel.count == 1
        deleteButton.isEnabled = sel.contains { !$0.isMissing }
        let missing = allRows.filter { $0.isMissing && !$0.place.isEmpty }.count
        findMissingButton.isEnabled = finding || missing > 0
        if !finding {
            findMissingButton.title = missing > 0 ? "Find Missing (\(missing))\u{2026}" : "Find Missing\u{2026}"
        }
    }

    private func change(_ block: () -> Void) {
        internalChange = true
        block()
        var places = [(facility: String, location: String)]()
        for r in allRows where !r.place.isEmpty { places.append((facility: r.name, location: r.place)) }
        AddressBook.shared.learnPlaces(places)
        internalChange = false
        refresh()
    }

    private func store(_ address: String, for r: Row) {
        if r.isMissing {
            AddressBook.shared.setAddress(address, for: r.name)
        } else {
            AddressBook.shared.setAddress(address, forKey: r.key)
        }
    }

    private func info(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.addButton(withTitle: "OK")
        a.runModal()
    }

    @objc private func bookChanged() {
        if !internalChange && (window?.isVisible ?? false) { refresh() }
    }

    @objc private func searchChanged() {
        refresh()
    }

    // MARK: Table

    func numberOfRows(in tableView: NSTableView) -> Int {
        return rows.count
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updateButtons()
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let col = tableColumn, row < rows.count else { return nil }
        let r = rows[row]
        let id = col.identifier
        let dim: CGFloat = r.visits > 0 ? 1.0 : 0.55
        switch id.rawValue {
        case "verified":
            let cell = (tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView) ?? checkCell(id)
            if let b = cell.viewWithTag(101) as? NSButton {
                b.state = r.verified ? .on : .off
                b.isEnabled = !r.isMissing
            }
            return cell
        case "name":
            let cell = (tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView)
                ?? textCell(id, editable: false, align: .left)
            cell.textField?.stringValue = r.name
            cell.textField?.alphaValue = dim
            cell.toolTip = r.name
            return cell
        case "address":
            let cell = (tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView)
                ?? textCell(id, editable: true, align: .left)
            cell.textField?.stringValue = r.address
            cell.textField?.placeholderString = r.isMissing ? "No address yet" : "Address"
            cell.textField?.alphaValue = dim
            cell.toolTip = r.address
            return cell
        default:
            let cell = (tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView)
                ?? textCell(id, editable: false, align: .center)
            cell.textField?.stringValue = r.visits > 0 ? "\(r.visits)" : "\u{2014}"
            cell.textField?.alphaValue = dim
            return cell
        }
    }

    private func textCell(_ id: NSUserInterfaceItemIdentifier, editable: Bool, align: NSTextAlignment) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = id
        let tf = NSTextField(labelWithString: "")
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.font = NSFont.systemFont(ofSize: 13)
        tf.lineBreakMode = .byTruncatingTail
        tf.alignment = align
        if editable {
            tf.isEditable = true
            tf.isSelectable = true
            tf.target = self
            tf.action = #selector(addressEdited(_:))
        }
        cell.addSubview(tf)
        cell.textField = tf
        NSLayoutConstraint.activate([
            tf.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
            tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        return cell
    }

    private func checkCell(_ id: NSUserInterfaceItemIdentifier) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = id
        let b = NSButton(checkboxWithTitle: "", target: self, action: #selector(verifiedToggled(_:)))
        b.translatesAutoresizingMaskIntoConstraints = false
        b.tag = 101
        b.title = ""
        b.imagePosition = .imageOnly
        cell.addSubview(b)
        NSLayoutConstraint.activate([
            b.centerXAnchor.constraint(equalTo: cell.centerXAnchor),
            b.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        return cell
    }

    // MARK: Edit actions

    @objc private func addressEdited(_ sender: NSTextField) {
        let row = table.row(for: sender)
        guard row >= 0, row < rows.count else { return }
        let r = rows[row]
        let text = sender.stringValue
        change { store(text, for: r) }
    }

    @objc private func verifiedToggled(_ sender: NSButton) {
        let row = table.row(for: sender)
        guard row >= 0, row < rows.count else { return }
        let key = rows[row].key
        let on = (sender.state == .on)
        change { AddressBook.shared.setVerified(on, forKey: key) }
    }

    @objc private func quickNameEntered() {
        window?.makeFirstResponder(quickAddress)
    }

    @objc private func quickAddTapped() {
        let n = quickName.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let a = quickAddress.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if n.isEmpty || a.isEmpty {
            window?.makeFirstResponder(n.isEmpty ? quickName : quickAddress)
            return
        }
        change { AddressBook.shared.addEntry(name: n, address: a) }
        quickName.stringValue = ""
        quickAddress.stringValue = ""
        window?.makeFirstResponder(quickName)
    }

    @objc private func pasteTapped() {
        let alert = NSAlert()
        alert.messageText = "Paste a list of addresses"
        alert.informativeText = "One facility per line, written as:  Facility name | street address, city, state ZIP\n(A tab between the two parts also works.) Use the facility names exactly as they appear in your records."
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 520, height: 190))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 520, height: 190))
        tv.isRichText = false
        tv.font = NSFont.systemFont(ofSize: 12)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        scroll.documentView = tv
        alert.accessoryView = scroll
        alert.window.initialFirstResponder = tv
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        var pairs = [(String, String)]()
        var skipped = 0
        for raw in tv.string.components(separatedBy: CharacterSet.newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            var parts = line.components(separatedBy: "|")
            if parts.count < 2 { parts = line.components(separatedBy: "\t") }
            if parts.count < 2 {
                skipped += 1
                continue
            }
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            let addr = parts.dropFirst().joined(separator: ", ").trimmingCharacters(in: .whitespaces)
            if name.isEmpty || addr.isEmpty {
                skipped += 1
                continue
            }
            pairs.append((name, addr))
        }
        if pairs.isEmpty && skipped == 0 { return }
        change {
            for p in pairs { AddressBook.shared.addEntry(name: p.0, address: p.1) }
        }
        var msg = "\(pairs.count) address\(pairs.count == 1 ? "" : "es") added or updated."
        if skipped > 0 { msg += "\n\(skipped) line\(skipped == 1 ? "" : "s") skipped because they weren't in the \"name | address\" form." }
        info("Paste complete", msg)
    }

    @objc private func bulkTapped() {
        let sel = selectedRows()
        guard !sel.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = sel.count == 1 ? "Set address" : "Set one address for \(sel.count) facilities"
        var names = sel.prefix(5).map { $0.name }
        if sel.count > 5 { names.append("\u{2026} and \(sel.count - 5) more") }
        alert.informativeText = names.joined(separator: "\n")
        alert.addButton(withTitle: "Set Address")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 380, height: 24))
        field.placeholderString = "Street address, city, state ZIP"
        let existing = Set(sel.map { $0.address })
        if existing.count == 1, let only = existing.first { field.stringValue = only }
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return }
        change {
            for r in sel { store(text, for: r) }
        }
    }

    @objc private func deleteTapped() {
        let sel = selectedRows().filter { !$0.isMissing }
        guard !sel.isEmpty else { return }
        let alert = NSAlert()
        if sel.count == 1 {
            alert.messageText = "Delete this address?"
            alert.informativeText = "\(sel[0].name)\n\(sel[0].address)\n\nVisits at this facility will show a blank address again."
        } else {
            alert.messageText = "Delete \(sel.count) addresses?"
            alert.informativeText = "Visits at those facilities will show a blank address again."
        }
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        change {
            for r in sel { AddressBook.shared.removeEntry(forKey: r.key) }
        }
    }

    // MARK: Lookups

    @objc private func lookupTapped() {
        let sel = selectedRows()
        guard sel.count == 1 else { return }
        let r = sel[0]
        if r.place.isEmpty {
            info("No city on record", "Chartwell searches by facility name and city. Load a records file that includes this facility, or use the wand in the main table.")
            return
        }
        guard AddressFinder.confirmConsent() else { return }
        AddressFinder.find(facility: r.name, location: r.place) { [weak self] outcome in
            guard let me = self else { return }
            AddressFinder.present(outcome, facility: r.name, in: me.window) { chosen in
                me.change { me.store(chosen, for: r) }
            }
        }
    }

    @objc private func findMissingTapped() {
        if finding {
            stopRequested = true
            findMissingButton.title = "Stopping\u{2026}"
            return
        }
        let targets = allRows.filter { $0.isMissing && !$0.place.isEmpty }
        if targets.isEmpty {
            info("Nothing to look up", "Every facility in the loaded file already has an address, or no city is known for the missing ones.")
            return
        }
        guard AddressFinder.confirmConsent() else { return }
        finding = true
        stopRequested = false
        findMissingButton.title = "Stop"
        runQueue(targets)
    }

    private func afterDelay(_ block: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: block)
    }

    private func runQueue(_ targets: [Row]) {
        var pending = targets
        var noMatch = [String]()
        var applied = 0
        let total = targets.count

        func finish(_ failure: String?) {
            self.finding = false
            self.stopRequested = false
            self.refresh()
            var parts = ["\(applied) address\(applied == 1 ? "" : "es") added."]
            if !noMatch.isEmpty {
                var shown = noMatch.prefix(6).joined(separator: "; ")
                if noMatch.count > 6 { shown += "; \u{2026}" }
                parts.append("No confident match for \(noMatch.count): \(shown)")
            }
            if let f = failure { parts.append("Stopped early: \(f)") }
            self.info("Find Missing finished", parts.joined(separator: "\n\n"))
        }

        func next() {
            if self.stopRequested || pending.isEmpty {
                finish(nil)
                return
            }
            let t = pending.removeFirst()
            self.status.stringValue = "Looking up \(total - pending.count) of \(total): \(t.name)"
            AddressFinder.find(facility: t.name, location: t.place) { outcome in
                switch outcome {
                case .failed(let message):
                    finish(message)
                case .notEnough:
                    noMatch.append(t.name)
                    self.afterDelay(next)
                case .suggestions:
                    AddressFinder.present(outcome, facility: t.name, in: self.window, done: {
                        self.afterDelay(next)
                    }) { chosen in
                        self.change { self.store(chosen, for: t) }
                        applied += 1
                    }
                }
            }
        }
        next()
    }

    // MARK: Import / export

    @objc private func importTapped() {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["json"]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a Chartwell address book file"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url), let result = AddressBook.shared.importData(data) else {
            info("Couldn't import that file", "It doesn't look like a Chartwell address book export.")
            return
        }
        refresh()
        info("Import complete", "\(result.added) added, \(result.updated) updated.")
    }

    @objc private func exportTapped() {
        guard let data = AddressBook.shared.exportData() else { return }
        let panel = NSSavePanel()
        panel.allowedFileTypes = ["json"]
        panel.nameFieldStringValue = SafeSave.timestampedName("Chartwell Address Book", ext: "json")
        panel.message = "Save a backup of your addresses"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let target = SafeSave.uniqueURL(url)
        do {
            try data.write(to: target, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([target])
            SafeSave.notifyIfRenamed(requested: url, saved: target)
        } catch {
            info("Couldn't save the file", error.localizedDescription)
        }
    }
}
