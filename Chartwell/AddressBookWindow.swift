import Cocoa

final class AddressBookWindow: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    static let shared = AddressBookWindow()

    private struct Row {
        let key: String
        let name: String
        let address: String
        let verified: Bool
        let visits: Int
    }

    private var window: NSWindow?
    private let table = NSTableView()
    private let search = NSSearchField()
    private let status = NSTextField(labelWithString: "")
    private let addButton = NSButton(title: "Add\u{2026}", target: nil, action: nil)
    private let deleteButton = NSButton(title: "Delete", target: nil, action: nil)
    private let lookupButton = NSButton(title: "Look Up", target: nil, action: nil)
    private let importButton = NSButton(title: "Import\u{2026}", target: nil, action: nil)
    private let exportButton = NSButton(title: "Export\u{2026}", target: nil, action: nil)

    private var context: (() -> (usage: [String: Int], locations: [String: String]))?
    private var rows = [Row]()
    private var locations = [String: String]()
    private var internalChange = false

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(bookChanged),
                                               name: AddressBook.didChange, object: nil)
    }

    // MARK: Show

    func show(context: @escaping () -> (usage: [String: Int], locations: [String: String])) {
        self.context = context
        if window == nil { build() }
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func build() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 500),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: false)
        w.title = "Address Book"
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 740, height: 340)
        guard let content = w.contentView else { return }

        search.placeholderString = "Search facility or address"
        search.sendsSearchStringImmediately = true
        search.target = self
        search.action = #selector(searchChanged)

        for b in [addButton, deleteButton, lookupButton, importButton, exportButton] {
            b.bezelStyle = .rounded
            b.target = self
        }
        addButton.action = #selector(addTapped)
        deleteButton.action = #selector(deleteTapped)
        lookupButton.action = #selector(lookupTapped)
        importButton.action = #selector(importTapped)
        exportButton.action = #selector(exportTapped)
        lookupButton.image = Glyph.image(.wand, size: 14, color: Theme.accent)
        lookupButton.imagePosition = .imageLeft
        deleteButton.isEnabled = false
        lookupButton.isEnabled = false

        status.font = NSFont.systemFont(ofSize: 11)
        status.textColor = Theme.secondaryText

        let specs: [(String, String, CGFloat, CGFloat)] = [
            ("verified", "\u{2713}", 52, 52),
            ("name", "Facility", 250, 140),
            ("address", "Address", 340, 160),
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
        table.usesAlternatingRowBackgroundColors = true
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let views: [NSView] = [search, addButton, deleteButton, lookupButton, importButton, exportButton, scroll, status]
        for v in views {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            search.topAnchor.constraint(equalTo: content.topAnchor, constant: 14),
            search.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            search.widthAnchor.constraint(equalToConstant: 240),

            exportButton.centerYAnchor.constraint(equalTo: search.centerYAnchor),
            exportButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            importButton.centerYAnchor.constraint(equalTo: search.centerYAnchor),
            importButton.trailingAnchor.constraint(equalTo: exportButton.leadingAnchor, constant: -8),
            lookupButton.centerYAnchor.constraint(equalTo: search.centerYAnchor),
            lookupButton.trailingAnchor.constraint(equalTo: importButton.leadingAnchor, constant: -20),
            deleteButton.centerYAnchor.constraint(equalTo: search.centerYAnchor),
            deleteButton.trailingAnchor.constraint(equalTo: lookupButton.leadingAnchor, constant: -8),
            addButton.centerYAnchor.constraint(equalTo: search.centerYAnchor),
            addButton.trailingAnchor.constraint(equalTo: deleteButton.leadingAnchor, constant: -8),

            scroll.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 12),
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
        let empty: (usage: [String: Int], locations: [String: String]) = ([:], [:])
        let ctx = context?() ?? empty
        locations = ctx.locations
        let selectedKey: String? = (table.selectedRow >= 0 && table.selectedRow < rows.count) ? rows[table.selectedRow].key : nil
        let q = search.stringValue.trimmingCharacters(in: .whitespaces).lowercased()
        let all = AddressBook.shared.entries
        var list = [Row]()
        for e in all {
            if !q.isEmpty && !e.name.lowercased().contains(q) && !e.address.lowercased().contains(q) { continue }
            list.append(Row(key: e.key, name: e.name, address: e.address, verified: e.verified,
                            visits: ctx.usage[e.key] ?? 0))
        }
        list.sort { a, b in
            if (a.visits > 0) != (b.visits > 0) { return a.visits > 0 }
            return a.name.lowercased() < b.name.lowercased()
        }
        rows = list
        table.reloadData()
        if let k = selectedKey, let i = rows.firstIndex(where: { $0.key == k }) {
            table.selectRowIndexes(IndexSet(integer: i), byExtendingSelection: false)
        }
        let used = all.filter { (ctx.usage[$0.key] ?? 0) > 0 }.count
        status.stringValue = "\(rows.count) shown  \u{2022}  \(all.count) saved  \u{2022}  \(used) used in the loaded file"
        updateButtons()
    }

    private func updateButtons() {
        let has = table.selectedRow >= 0
        deleteButton.isEnabled = has
        lookupButton.isEnabled = has
    }

    private func change(_ block: () -> Void) {
        internalChange = true
        block()
        internalChange = false
        refresh()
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
            (cell.viewWithTag(101) as? NSButton)?.state = r.verified ? .on : .off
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
            tf.placeholderString = "Address"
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

    // MARK: Actions

    @objc private func addressEdited(_ sender: NSTextField) {
        let row = table.row(for: sender)
        guard row >= 0, row < rows.count else { return }
        let key = rows[row].key
        let text = sender.stringValue
        change { AddressBook.shared.setAddress(text, forKey: key) }
    }

    @objc private func verifiedToggled(_ sender: NSButton) {
        let row = table.row(for: sender)
        guard row >= 0, row < rows.count else { return }
        let key = rows[row].key
        let on = (sender.state == .on)
        change { AddressBook.shared.setVerified(on, forKey: key) }
    }

    @objc private func addTapped() {
        let alert = NSAlert()
        alert.messageText = "Add an address"
        alert.informativeText = "Use the facility name exactly as it appears in your records so it matches."
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 360, height: 58))
        let nameField = NSTextField(frame: NSRect(x: 0, y: 34, width: 360, height: 24))
        nameField.placeholderString = "Facility name"
        let addrField = NSTextField(frame: NSRect(x: 0, y: 0, width: 360, height: 24))
        addrField.placeholderString = "Street address, city, state ZIP"
        box.addSubview(nameField)
        box.addSubview(addrField)
        alert.accessoryView = box
        alert.window.initialFirstResponder = nameField
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let n = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let a = addrField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if n.isEmpty || a.isEmpty { return }
        change { AddressBook.shared.addEntry(name: n, address: a) }
    }

    @objc private func deleteTapped() {
        let row = table.selectedRow
        guard row >= 0, row < rows.count else { return }
        let r = rows[row]
        let alert = NSAlert()
        alert.messageText = "Delete this address?"
        alert.informativeText = "\(r.name)\n\(r.address)\n\nVisits at this facility will show a blank address again."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        change { AddressBook.shared.removeEntry(forKey: r.key) }
    }

    @objc private func lookupTapped() {
        let row = table.selectedRow
        guard row >= 0, row < rows.count else { return }
        let r = rows[row]
        let savedPlace = AddressBook.shared.location(forKey: r.key)
        guard let loc = locations[r.key] ?? (savedPlace.isEmpty ? nil : savedPlace), !loc.isEmpty else {
            info("No city on record", "Chartwell searches by facility name and city. Load a records file that includes this facility, or use the wand in the main table.")
            return
        }
        guard AddressFinder.confirmConsent() else { return }
        let name = r.name
        let key = r.key
        AddressFinder.find(facility: name, location: loc) { [weak self] outcome in
            guard let me = self else { return }
            AddressFinder.present(outcome, facility: name, in: me.window) { chosen in
                me.change { AddressBook.shared.setAddress(chosen, forKey: key) }
            }
        }
    }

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
        panel.nameFieldStringValue = "Chartwell Address Book.json"
        panel.message = "Save a backup of your addresses"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            info("Couldn't save the file", error.localizedDescription)
        }
    }
}
