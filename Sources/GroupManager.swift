import AppKit

final class GroupManager: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    static let shared = GroupManager()
    private let store = Store.shared
    private var window: NSWindow!
    private var tableView: NSTableView!
    private var editButton: NSButton!
    private var deleteButton: NSButton!
    private var rows: [[String: Any]] = []
    private var onChange: (() -> Void)?

    func show(onChange: (() -> Void)? = nil) {
        self.onChange = onChange
        if window == nil { buildWindow() }
        reload()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func buildWindow() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 340),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered, defer: false)
        window.title = "Grupos — GDW Vault"
        window.minSize = NSSize(width: 360, height: 260)
        window.isReleasedWhenClosed = false
        window.center()

        tableView = NSTableView()
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(editSelected)
        tableView.usesAlternatingRowBackgroundColors = true
        let nameColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        nameColumn.title = "Grupo"
        nameColumn.width = 290
        let countColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("count"))
        countColumn.title = "Conexiones"
        countColumn.width = 100
        tableView.addTableColumn(nameColumn)
        tableView.addTableColumn(countColumn)

        let scroll = NSScrollView()
        scroll.documentView = tableView
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let newButton = NSButton(title: "Nuevo grupo…", target: self, action: #selector(createGroup))
        newButton.bezelStyle = .rounded
        editButton = NSButton(title: "Renombrar…", target: self, action: #selector(editSelected))
        editButton.bezelStyle = .rounded
        deleteButton = NSButton(title: "Eliminar…", target: self, action: #selector(deleteSelected))
        deleteButton.bezelStyle = .rounded
        let closeButton = NSButton(title: "Cerrar", target: self, action: #selector(closeWindow))
        closeButton.bezelStyle = .rounded
        closeButton.keyEquivalent = "\u{1b}"

        let buttons = NSStackView(views: [newButton, editButton, deleteButton, NSView(), closeButton])
        buttons.translatesAutoresizingMaskIntoConstraints = false
        buttons.spacing = 8
        let content = NSView()
        content.addSubview(scroll)
        content.addSubview(buttons)
        window.contentView = content

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            buttons.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 12),
            buttons.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            buttons.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12),
        ])
        updateButtons()
    }

    private func reload() {
        rows = store.listGroups().map { group in
            var row = group
            let id = group["id"] as? Int ?? 0
            row["connection_count"] = store.listConnections(groupId: id).count
            return row
        }
        tableView.reloadData()
        updateButtons()
    }

    private func selectedGroup() -> [String: Any]? {
        let index = tableView.selectedRow
        guard index >= 0, index < rows.count else { return nil }
        return rows[index]
    }

    private func updateButtons() {
        let hasSelection = (tableView?.selectedRow ?? -1) >= 0
        editButton?.isEnabled = hasSelection
        deleteButton?.isEnabled = hasSelection
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
        guard row < rows.count else { return nil }
        switch tableColumn?.identifier.rawValue {
        case "name": return rows[row]["name"] as? String
        case "count": return rows[row]["connection_count"] as? Int
        default: return nil
        }
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updateButtons()
    }

    @objc private func createGroup() {
        let alert = nameAlert(title: "Nuevo grupo", value: "")
        guard alert.runModal() == .alertFirstButtonReturn,
              let name = (alert.accessoryView as? NSTextField)?.stringValue
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else { return }
        guard !store.listGroups().contains(where: {
            ($0["name"] as? String)?.caseInsensitiveCompare(name) == .orderedSame
        }), store.upsertGroup(name) > 0 else {
            showError("Ya existe un grupo con ese nombre.")
            return
        }
        didChange()
    }

    @objc private func editSelected() {
        guard let group = selectedGroup(), let id = group["id"] as? Int,
              let currentName = group["name"] as? String else { return }
        let alert = nameAlert(title: "Renombrar grupo", value: currentName)
        guard alert.runModal() == .alertFirstButtonReturn,
              let name = (alert.accessoryView as? NSTextField)?.stringValue
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else { return }
        guard !store.listGroups().contains(where: {
            ($0["id"] as? Int) != id
                && ($0["name"] as? String)?.caseInsensitiveCompare(name) == .orderedSame
        }), store.renameGroup(id: id, name: name) else {
            showError("No se pudo renombrar el grupo. Comprueba que el nombre no esté en uso.")
            return
        }
        didChange()
    }

    @objc private func deleteSelected() {
        guard let group = selectedGroup(), let id = group["id"] as? Int,
              let name = group["name"] as? String else { return }
        let connectionCount = group["connection_count"] as? Int ?? 0
        let alert = NSAlert()
        alert.messageText = "¿Eliminar el grupo «\(name)»?"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Eliminar")
        alert.addButton(withTitle: "Cancelar")

        var destinationPopup: NSPopUpButton?
        if connectionCount > 0 {
            alert.informativeText = "\(connectionCount) conexiones se moverán a otro grupo. Sus datos y secretos se conservarán."
            let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 280, height: 26), pullsDown: false)
            for destination in rows where (destination["id"] as? Int) != id {
                popup.addItem(withTitle: destination["name"] as? String ?? "")
                popup.lastItem?.representedObject = destination["id"]
            }
            guard popup.numberOfItems > 0 else {
                showError("Crea otro grupo antes de eliminar este grupo con conexiones.")
                return
            }
            alert.accessoryView = popup
            destinationPopup = popup
        } else {
            alert.informativeText = "Este grupo está vacío."
        }

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let succeeded: Bool
        if let destinationId = destinationPopup?.selectedItem?.representedObject as? Int {
            succeeded = store.moveConnectionsAndDeleteGroup(id: id, destinationId: destinationId)
        } else {
            succeeded = store.deleteGroup(id: id)
        }
        guard succeeded else {
            showError("No se pudo eliminar el grupo. Puede haber conexiones con el mismo nombre en el grupo de destino; renómbralas y vuelve a intentarlo.")
            return
        }
        didChange()
    }

    private func nameAlert(title: String, value: String) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = title
        alert.addButton(withTitle: "Guardar")
        alert.addButton(withTitle: "Cancelar")
        let field = NSTextField(string: value)
        field.frame = NSRect(x: 0, y: 0, width: 280, height: 24)
        alert.accessoryView = field
        return alert
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "No se pudo completar la operación"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }

    private func didChange() {
        reload()
        onChange?()
    }

    @objc private func closeWindow() {
        window.orderOut(nil)
    }
}
