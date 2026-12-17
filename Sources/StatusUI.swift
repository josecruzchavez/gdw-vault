import AppKit
import Darwin
import UniformTypeIdentifiers

final class StatusUI: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let showRequestNotification = "mx.gdw.vault.show-status-item"
    private static let launchAgentLabel = "mx.gdw.vault"
    private var item: NSStatusItem!
    private var menu: NSMenu!
    private var isMenuOpen = false
    private var isPresentingMenu = false
    private var pendingShowRequestID: String?
    private var pendingShowStarted: UInt64 = 0
    private var menuWillOpenCount = 0
    private var menuNeedsUpdateCount = 0
    private let databaseService = DatabaseService()
    private let store = Store.shared
    private let importer = FileZillaImporter()
    private let aboutLinks: [(title: String, address: String)] = [
        ("josecruzchavez.com", "https://josecruzchavez.com"),
        ("Sitio del proyecto · vault.gdw.mx", "https://vault.gdw.mx"),
        ("GDW · desarrollos", "https://gdw.mx"),
        ("Código fuente en GitHub", "https://github.com/josecruzchavez/gdw-vault"),
        ("Invítame un cafecito", "https://www.paypal.com/paypalme/gestiondigitalweb")
    ]

    func applicationWillFinishLaunching(_ notification: Notification) {
        DiagnosticLogger.record("will_finish_launching", uiState())
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        DiagnosticLogger.record("did_finish_launching_begin", uiState())
        DiagnosticLogger.appLaunched()
        databaseService.start()
        MainThreadWatchdog.shared.start()
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleShowRequest(_:)),
            name: Notification.Name(Self.showRequestNotification),
            object: nil
        )
        DiagnosticLogger.record(
            "show_observer_registered",
            "notification=\(Self.showRequestNotification) \(uiState())")
        createStatusItem()
        ReleaseChecker.shared.start { [weak self] update in
            self?.item.button?.toolTip = update.map {
                "GDW Vault — versión \($0.version) disponible"
            } ?? "GDW Vault (nativo)"
        }
        let xpcServiceName = ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"] ?? "none"
        let launchedByAgent = xpcServiceName == Self.launchAgentLabel
        DiagnosticLogger.record(
            "launch_context",
            "launched_by_agent=\(launchedByAgent) xpc_service_name=\(xpcServiceName) \(uiState())")
        if !launchedByAgent {
            // Apertura manual desde Finder/Aplicaciones: mostrar el menú de
            // inmediato para que abrir la app siempre tenga una respuesta
            // visible. El LaunchAgent de inicio de sesión no abre el menú.
            let requestID = "launch-\(String(UUID().uuidString.prefix(8)))"
            DiagnosticLogger.record("launch_show_menu_requested", "request_id=\(requestID) \(uiState())")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self, self.item != nil else { return }
                self.enqueueShowMenu(requestID: requestID)
            }
        }
        DiagnosticLogger.record("did_finish_launching_end", uiState())
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        DiagnosticLogger.record("app_did_become_active", uiState())
        if pendingShowRequestID != nil {
            DispatchQueue.main.async { [weak self] in
                self?.presentPendingStatusMenu()
            }
        }
    }

    func applicationWillResignActive(_ notification: Notification) {
        DiagnosticLogger.record("app_will_resign_active", uiState())
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        DiagnosticLogger.record("app_should_handle_reopen", "has_visible_windows=\(flag) \(uiState())")
        if item != nil {
            let requestID = "reopen-\(String(UUID().uuidString.prefix(8)))"
            enqueueShowMenu(requestID: requestID)
        }
        return true
    }

    static func requestExistingInstanceToShow() {
        let requestID = String(UUID().uuidString.prefix(12))
        let senderPID = String(ProcessInfo.processInfo.processIdentifier)
        let bundleID = Bundle.main.bundleIdentifier ?? "unknown"
        DiagnosticLogger.record(
            "show_request_post_begin",
            "request_id=\(requestID) sender_pid=\(senderPID) bundle=\(bundleID) main_thread=\(Thread.isMainThread)")
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name(showRequestNotification),
            object: nil,
            userInfo: [
                "request_id": requestID,
                "sender_pid": senderPID,
            ],
            deliverImmediately: true
        )
        DiagnosticLogger.record(
            "show_request_post_end",
            "request_id=\(requestID) sender_pid=\(senderPID)")
    }

    @objc private func handleShowRequest(_ notification: Notification) {
        let requestID = notification.userInfo?["request_id"] as? String ?? "none"
        let senderPID = notification.userInfo?["sender_pid"] as? String ?? "none"
        DiagnosticLogger.record(
            "show_request_received",
            "request_id=\(requestID) sender_pid=\(senderPID) notification=\(notification.name.rawValue) \(uiState())")
        guard item != nil else {
            DiagnosticLogger.record("show_request_create_status_item", "request_id=\(requestID) \(uiState())")
            createStatusItem()
            DiagnosticLogger.record("show_request_status_item_created", "request_id=\(requestID) \(uiState())")
            return
        }
        enqueueShowMenu(requestID: requestID)
    }

    /// Programa la apertura del menú fuera del callback de la notificación
    /// distribuida. No se usa `performClick`: en una app accessory sin ventanas
    /// macOS puede no activarla y el clic sintético deja el tracking loop del
    /// botón bloqueado (el hilo principal deja de atender señales y después el
    /// watchdog termina el proceso). `NSMenu.popUp` anclado a la pantalla abre
    /// el menú de forma fiable aunque la app siga inactiva.
    private func enqueueShowMenu(requestID: String) {
        if isMenuOpen || isPresentingMenu {
            DiagnosticLogger.record("show_request_ignored_menu_open", "request_id=\(requestID) \(uiState())")
            return
        }
        if pendingShowRequestID != nil {
            DiagnosticLogger.record(
                "show_request_coalesced",
                "request_id=\(requestID) pending_request_id=\(pendingShowRequestID ?? "none") \(uiState())")
            return
        }

        pendingShowRequestID = requestID
        pendingShowStarted = DispatchTime.now().uptimeNanoseconds
        DispatchQueue.main.async { [weak self] in
            self?.presentPendingStatusMenu()
        }
    }

    private func presentPendingStatusMenu() {
        guard let requestID = pendingShowRequestID else { return }
        pendingShowRequestID = nil
        guard !isMenuOpen, !isPresentingMenu, let button = item.button else {
            DiagnosticLogger.record("show_request_menu_skipped", "request_id=\(requestID) \(uiState())")
            return
        }

        let app = NSApplication.shared
        DiagnosticLogger.record("show_request_activate_begin", "request_id=\(requestID) \(uiState())")
        if #available(macOS 14.0, *) {
            app.activate()
        } else {
            app.activate(ignoringOtherApps: true)
        }
        DiagnosticLogger.record("show_request_activate_end", "request_id=\(requestID) \(uiState())")

        let openCountBefore = menuWillOpenCount
        let clickStarted = DispatchTime.now().uptimeNanoseconds
        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let screenRect = button.window?.convertToScreen(buttonRectInWindow)
        DiagnosticLogger.record(
            "show_request_menu_popup_begin",
            "request_id=\(requestID) button_exists=true anchor_available=\(screenRect != nil) menu_open_count=\(openCountBefore) \(uiState())")
        isPresentingMenu = true
        let selected: Bool
        if let screenRect {
            let location = NSPoint(x: screenRect.minX, y: screenRect.minY)
            selected = menu.popUp(positioning: nil, at: location, in: nil)
        } else {
            DiagnosticLogger.record("show_request_menu_unavailable", "request_id=\(requestID) \(uiState())")
            selected = false
        }
        isPresentingMenu = false
        let clickElapsedMs = (DispatchTime.now().uptimeNanoseconds - clickStarted) / 1_000_000
        let totalElapsedMs = (DispatchTime.now().uptimeNanoseconds - pendingShowStarted) / 1_000_000
        DiagnosticLogger.record(
            "show_request_menu_popup_end",
            "request_id=\(requestID) duration_ms=\(clickElapsedMs) total_ms=\(totalElapsedMs) selected=\(selected) menu_opened=\(menuWillOpenCount > openCountBefore) menu_open_count=\(menuWillOpenCount) \(uiState())")

        for delayMs in [100, 500] {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(delayMs)) { [weak self] in
                guard let self else { return }
                DiagnosticLogger.record(
                    "show_request_settled",
                    "request_id=\(requestID) target_delay_ms=\(delayMs) menu_opened=\(self.menuWillOpenCount > openCountBefore) \(self.uiState())")
            }
        }
    }

    private func uiState() -> String {
        guard Thread.isMainThread else {
            return "main_thread=false pid=\(ProcessInfo.processInfo.processIdentifier)"
        }
        let app = NSApplication.shared
        let policy: String
        switch app.activationPolicy() {
        case .regular: policy = "regular"
        case .accessory: policy = "accessory"
        case .prohibited: policy = "prohibited"
        @unknown default: policy = "unknown"
        }
        let currentEvent = app.currentEvent.map { "\($0.type.rawValue)" } ?? "none"
        return "main_thread=true pid=\(ProcessInfo.processInfo.processIdentifier) active=\(app.isActive) hidden=\(app.isHidden) running=\(app.isRunning) modal=\(app.modalWindow != nil) key_window=\(app.keyWindow != nil) main_window=\(app.mainWindow != nil) policy=\(policy) current_event=\(currentEvent) item=\(item != nil) button=\(item?.button != nil) item_visible=\(item?.isVisible ?? false) button_window_visible=\(item?.button?.window?.isVisible ?? false) menu_open=\(isMenuOpen) menu_open_count=\(menuWillOpenCount)"
    }

    private func createStatusItem() {
        DiagnosticLogger.record("status_item_create_begin", uiState())
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        menu = NSMenu()
        menu.delegate = self
        item.menu = menu

        let icon = statusIcon()
        item.button?.image = icon
        item.button?.toolTip = "GDW Vault (nativo)"
        DiagnosticLogger.record(
            "status_item_created",
            "button_exists=\(item.button != nil) icon_named=\(NSImage(named: "StatusIcon") != nil) \(uiState())")

        rebuild()
    }

    /// Icono de la barra de menús: template image (negro + alfa); macOS la pinta
    /// negro en barra clara y blanco en barra oscura automáticamente.
    private func statusIcon() -> NSImage {
        if let img = NSImage(named: "StatusIcon") {
            img.isTemplate = true
            img.size = NSSize(width: 18, height: 18)
            return img
        }
        // Fallback si el recurso no está en el bundle.
        let fallback = NSImage(systemSymbolName: "lock", accessibilityDescription: "GDW Vault")!
        return fallback.withSymbolConfiguration(.init(pointSize: 15, weight: .medium))!
    }

    private func rebuild() {
        menu.removeAllItems()

        let header = NSMenuItem(title: "GDW Vault — vault local", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        let manage = NSMenuItem(title: "Administrar conexiones…", action: #selector(openManager), keyEquivalent: "")
        manage.target = self
        menu.addItem(manage)

        let importMenuItem = NSMenuItem(title: "Importar", action: nil, keyEquivalent: "")
        let importSubmenu = NSMenu()
        let fileZillaItem = NSMenuItem(title: "Desde FileZilla…", action: #selector(chooseFileZillaImport), keyEquivalent: "i")
        fileZillaItem.target = self
        importSubmenu.addItem(fileZillaItem)
        let openSSHItem = NSMenuItem(title: "Desde OpenSSH…", action: #selector(chooseOpenSSHImport), keyEquivalent: "")
        openSSHItem.target = self
        importSubmenu.addItem(openSSHItem)
        let winSCPItem = NSMenuItem(title: "Desde WinSCP…", action: #selector(chooseWinSCPImport), keyEquivalent: "")
        winSCPItem.target = self
        importSubmenu.addItem(winSCPItem)
        importMenuItem.submenu = importSubmenu
        menu.addItem(importMenuItem)

        let count = store.listConnections().count
        let stats = NSMenuItem(title: count == 0 ? "Vault vacío — importa tus accesos" : "\(count) conexiones guardadas", action: nil, keyEquivalent: "")
        stats.isEnabled = false
        menu.addItem(stats)
        menu.addItem(.separator())

        // Grupos con sus conexiones como submenús
        for group in store.listGroups() {
            let groupName = group["name"] as? String ?? "?"
            let groupItem = NSMenuItem(title: "📁 \(groupName)", action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            let connections = store.listConnections(groupId: group["id"] as? Int)
            for conn in connections {
                let connName = conn["name"] as? String ?? "?"
                let proto = conn["protocol"] as? String ?? ""
                let connItem = NSMenuItem(title: "\(protoIcon(proto)) \(connName)", action: #selector(openConnection(_:)), keyEquivalent: "")
                connItem.target = self
                connItem.representedObject = conn["id"] as? Int
                submenu.addItem(connItem)
            }
            if connections.isEmpty {
                let empty = NSMenuItem(title: "(vacío)", action: nil, keyEquivalent: "")
                empty.isEnabled = false
                submenu.addItem(empty)
            }
            groupItem.submenu = submenu
            menu.addItem(groupItem)
        }

        menu.addItem(.separator())
        let about = NSMenuItem(title: "Acerca de", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let usage = NSMenuItem(title: "Seguridad y uso…", action: #selector(showUsageNotice), keyEquivalent: "")
        usage.target = self
        menu.addItem(usage)
        let checkUpdates = NSMenuItem(
            title: "Buscar actualizaciones…",
            action: #selector(checkForUpdates),
            keyEquivalent: "")
        checkUpdates.target = self
        menu.addItem(checkUpdates)
        if let update = ReleaseChecker.shared.availableUpdate {
            let updateItem = NSMenuItem(
                title: "Nueva versión \(update.version) disponible",
                action: #selector(openRelease(_:)),
                keyEquivalent: "")
            updateItem.target = self
            updateItem.representedObject = update.url
            menu.addItem(updateItem)
        }
        let diagnostics = NSMenuItem(title: "Abrir registro de diagnóstico…", action: #selector(openDiagnostics), keyEquivalent: "")
        diagnostics.target = self
        menu.addItem(diagnostics)
        let quit = NSMenuItem(title: "Salir", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    func applicationWillTerminate(_ notification: Notification) {
        DiagnosticLogger.record("app_will_terminate", uiState())
        DiagnosticLogger.appWillTerminate()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menuNeedsUpdateCount += 1
        let started = DispatchTime.now().uptimeNanoseconds
        DiagnosticLogger.record(
            "menu_needs_update_begin",
            "count=\(menuNeedsUpdateCount) \(uiState())")
        ReleaseChecker.shared.checkIfDue()
        rebuild()
        let elapsedMs = (DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
        DiagnosticLogger.record(
            "menu_needs_update_end",
            "count=\(menuNeedsUpdateCount) duration_ms=\(elapsedMs) items=\(menu.items.count) \(uiState())")
    }

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        menuWillOpenCount += 1
        MainThreadWatchdog.shared.setMenuTracking(true)
        DiagnosticLogger.record(
            "menu_will_open",
            "open_count=\(menuWillOpenCount) items=\(menu.items.count) \(uiState())")
    }

    func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
        MainThreadWatchdog.shared.setMenuTracking(false)
        DiagnosticLogger.record(
            "menu_did_close",
            "open_count=\(menuWillOpenCount) \(uiState())")
    }

    private func protoIcon(_ proto: String) -> String {
        switch proto {
        case "sftp", "ssh": return "🖥"
        case "ftp", "ftpes", "ftps": return "📂"
        case "mysql", "postgres": return "🗄"
        case "website", "admin", "api": return "🌐"
        default: return "🔗"
        }
    }

    // MARK: - Actions

    @objc private func openRelease(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL,
              NSWorkspace.shared.open(url) else {
            infoAlert("No se pudo abrir la versión", "Abre la página de releases de GDW Vault en GitHub.", warning: true)
            return
        }
    }

    @objc private func checkForUpdates() {
        DiagnosticLogger.record("action_check_for_updates", "\(uiState())")
        ReleaseChecker.shared.checkNow { [weak self] result in
            guard let self else { return }
            self.rebuild()
            let alert = NSAlert()
            switch result {
            case .success(let update):
                if let update {
                    alert.messageText = "Nueva versión disponible"
                    alert.informativeText = "GDW Vault \(update.version) está disponible."
                    alert.addButton(withTitle: "Ver release")
                    alert.addButton(withTitle: "Ahora no")
                    alert.alertStyle = .informational
                    if alert.runModal() == .alertFirstButtonReturn {
                        NSWorkspace.shared.open(update.url)
                    }
                    return
                }
                alert.messageText = "Tienes la versión más reciente"
                alert.informativeText = "No hay una versión más reciente de GDW Vault."
            case .failure(let error):
                alert.messageText = "No se pudieron buscar actualizaciones"
                alert.informativeText = error.localizedDescription
                alert.alertStyle = .warning
            }
            alert.addButton(withTitle: "Aceptar")
            alert.runModal()
        }
    }

    @objc private func chooseFileZillaImport() {
        let panel = NSOpenPanel()
        panel.title = "Selecciona el sites.xml de FileZilla"
        panel.allowedContentTypes = [UTType.xml]
        panel.canChooseDirectories = false
        panel.begin { [weak self] response in
            guard response == .OK, let path = panel.url?.path else { return }
            self?.runImport(path: path, showAlert: true)
        }
    }

    @objc private func chooseOpenSSHImport() {
        let panel = NSOpenPanel()
        panel.title = "Selecciona el archivo de configuración OpenSSH"
        panel.canChooseDirectories = false
        panel.begin { [weak self] response in
            guard response == .OK, let path = panel.url?.path else { return }
            self?.runOpenSSHImport(path: path)
        }
    }

    @objc private func chooseWinSCPImport() {
        let panel = NSOpenPanel()
        panel.title = "Selecciona el archivo INI exportado por WinSCP"
        panel.allowedContentTypes = [UTType(filenameExtension: "ini") ?? .plainText]
        panel.canChooseDirectories = false
        panel.begin { [weak self] response in
            guard response == .OK, let path = panel.url?.path else { return }
            self?.runWinSCPImport(path: path)
        }
    }

    private func runOpenSSHImport(path: String) {
        do {
            showImportSummary(try OpenSSHConfigImporter().importFile(at: path))
        } catch {
            showImportError(error)
        }
    }

    private func runWinSCPImport(path: String) {
        do {
            showImportSummary(try WinSCPImporter().importFile(at: path))
        } catch {
            showImportError(error)
        }
    }

    @discardableResult
    func runImport(path: String, showAlert: Bool) -> FileZillaImporter.Summary? {
        do {
            let summary = try importer.importFile(at: path)
            if showAlert { showImportSummary(summary) }
            return summary
        } catch {
            if showAlert {
                showImportError(error)
            } else {
                FileHandle.standardError.write(Data("Import error: \(error.localizedDescription)\n".utf8))
            }
            return nil
        }
    }

    private func showImportError(_ error: Error) {
        let alert = NSAlert(error: error)
        alert.runModal()
    }

    private func showImportSummary(_ summary: ConnectionImportSummary) {
        let alert = NSAlert()
        alert.messageText = "Importación completada"
        alert.informativeText = """
        Grupos: \(summary.groups)
        Conexiones importadas: \(summary.connections)
        Omitidas: \(summary.skipped)
        """
        alert.alertStyle = .informational
        alert.runModal()
    }

    @objc private func openConnection(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? Int,
              store.findConnection(id: id) != nil else { return }
        DiagnosticLogger.record("action_open_connection", "connection_id=\(id) \(uiState())")
        showConnectionDetails(id: id)
    }

    private func showConnectionDetails(id: Int) {
        while let conn = store.findConnection(id: id) {
            let name = conn["name"] as? String ?? "?"
            let group = conn["group_name"] as? String ?? ""
            let host = conn["host"] as? String ?? "-"
            let port = (conn["port"] as? Int).map(String.init) ?? "-"
            let user = conn["username"] as? String ?? "-"
            let proto = conn["protocol"] as? String ?? "-"

            var extras = ""
            let details = store.detailsDict(from: conn)
            let usesKeyAuth = details["auth"] == "key"
            let usesExternalTunnel = details["connection_access"] == "tunnel"
            let offersPasswordCopy = !usesKeyAuth
            let supportsSensitiveRead = ["ssh", "sftp"].contains(proto.lowercased())
            let sensitiveReadEnabled = SensitiveFilePolicy.isEnabled(in: details)
            if let context = details["ai_context"], !context.isEmpty {
                extras += "\nContexto para IA: \(context)"
            }
            if let database = details["database"], !database.isEmpty {
                extras += "\nBase de datos: \(database)"
            }
            if let url = details["url"], !url.isEmpty {
                extras += "\nURL: \(url)"
            }
            if usesKeyAuth {
                let keyName = (conn["key_id"] as? Int)
                    .flatMap { store.findKey(id: $0)?["name"] as? String } ?? "no disponible"
                extras += "\nAutenticación: 🔑 llave «\(keyName)»"
            } else if usesExternalTunnel {
                extras += "\nAcceso: requiere túnel externo (indicativo; GDW Vault no lo inicia ni detecta)"
            }
            if supportsSensitiveRead {
                extras += "\nLectura de archivos sensibles: \(sensitiveReadEnabled ? "permitida" : "bloqueada")"
            }

            let alert = NSAlert()
            alert.messageText = name
            alert.informativeText = """
            Grupo: \(group)
            Protocolo: \(proto)
            Host: \(host)
            Puerto: \(port)
            Usuario: \(user)\(extras)
            """
            if offersPasswordCopy {
                alert.addButton(withTitle: "Copiar password")
            }
            alert.addButton(withTitle: "Copiar comando de conexión")
            if supportsSensitiveRead {
                alert.addButton(withTitle: sensitiveReadEnabled
                    ? "Desactivar lectura de archivos sensibles"
                    : "Permitir lectura de archivos sensibles")
            }
            alert.addButton(withTitle: "Editar…")
            alert.addButton(withTitle: "Eliminar…")
            alert.addButton(withTitle: "Cerrar")
            alert.alertStyle = .informational

            let response = alert.runModal()
            let copyActionCount = offersPasswordCopy ? 2 : 1
            let firstButtonResponse = NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            let permissionResponse = NSApplication.ModalResponse(
                rawValue: firstButtonResponse + copyActionCount)
            if supportsSensitiveRead && response == permissionResponse {
                guard store.setSensitiveFileReadAccess(
                    connectionId: id, enabled: !sensitiveReadEnabled) else {
                    infoAlert(
                        "No se pudo actualizar el permiso",
                        "Inténtalo otra vez o edita la conexión.",
                        warning: true)
                    continue
                }
                continue
            }

            let editResponse = NSApplication.ModalResponse(
                rawValue: firstButtonResponse + copyActionCount + (supportsSensitiveRead ? 1 : 0))
            let deleteResponse = NSApplication.ModalResponse(
                rawValue: firstButtonResponse + copyActionCount + (supportsSensitiveRead ? 2 : 1))
            switch response {
            case .alertFirstButtonReturn:
                if offersPasswordCopy {
                    copyPassword(connection: conn)
                } else {
                    copyConnectionCommand(connection: conn)
                }
                return
            case .alertSecondButtonReturn where offersPasswordCopy:
                copyConnectionCommand(connection: conn)
                return
            case let selected where selected == editResponse:
                if let currentConnection = store.findConnection(id: id) {
                    ConnectionForm.show(editing: currentConnection)
                } else {
                    infoAlert("Conexión no disponible", "La conexión ya no existe.", warning: true)
                }
                return
            case let selected where selected == deleteResponse:
                confirmDelete(connection: conn)
                return
            default:
                return
            }
        }

        infoAlert("Conexión no disponible", "La conexión ya no existe.", warning: true)
    }

    @objc private func newConnection() {
        ConnectionForm.show()
    }

    @objc private func openManager() {
        DiagnosticLogger.record("action_open_manager", uiState())
        // Diferido: abrir ventanas dentro del callstack de cierre del menú
        // de la barra de estado corrompe el estado de animación de AppKit.
        DispatchQueue.main.async {
            ConnectionManager.shared.show()
        }
    }

    @objc private func openDiagnostics() {
        DiagnosticLogger.record("action_open_diagnostics", uiState())
        do {
            try DiagnosticLogger.openLog()
        } catch {
            DiagnosticLogger.record("action_open_diagnostics_failed", error.localizedDescription)
            infoAlert("No se pudo abrir el registro", error.localizedDescription, warning: true)
        }
    }

    @objc private func openKeys() {
        DiagnosticLogger.record("action_open_keys", uiState())
        DispatchQueue.main.async {
            KeysManager.shared.show()
        }
    }

    private func confirmDelete(connection: [String: Any]) {
        guard let id = connection["id"] as? Int else { return }
        let name = connection["name"] as? String ?? "?"
        let alert = NSAlert()
        alert.messageText = "¿Eliminar «\(name)»?"
        alert.informativeText = "Se borra la conexión y su password del Keychain. Esta acción no se puede deshacer."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Eliminar")
        alert.addButton(withTitle: "Cancelar")
        if alert.runModal() == .alertFirstButtonReturn {
            _ = store.deleteConnection(id: id)
        }
    }

    /// Arma el comando de conexión según el protocolo (sin password: la
    /// terminal lo pedirá al conectar).
    private func connectionCommand(_ conn: [String: Any]) -> String? {
        ConnectionCommandBuilder.build(conn)
    }

    private func copyConnectionCommand(connection: [String: Any]) {
        guard let command = connectionCommand(connection) else {
            let usesKeyAuth = store.detailsDict(from: connection)["auth"] == "key"
            if usesKeyAuth {
                infoAlert(
                    "Ruta de llave no disponible",
                    "No se encontró la ruta de llave privada asociada. Revisa «Llaves de acceso…».",
                    warning: true)
            } else {
                infoAlert(
                    "Sin comando para este protocolo",
                    "No hay un comando disponible para este tipo de conexión.",
                    warning: true)
            }
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        let name = connection["name"] as? String ?? "?"
        let usesKeyAuth = store.detailsDict(from: connection)["auth"] == "key"
        let authHint = usesKeyAuth
            ? "El comando usa la llave SSH configurada."
            : "La terminal te pedirá el password al conectar."
        let alert = NSAlert()
        alert.messageText = "Comando copiado — \(name)"
        alert.informativeText = "\(command)\n\n\(authHint)"
        alert.alertStyle = .informational
        alert.runModal()
    }

    // MARK: - Sincronización iCloud

    /// URL del snapshot en iCloud Drive (nil si iCloud no está disponible).
    private func icloudSnapshotURL() -> URL? {
        guard FileManager.default.ubiquityIdentityToken != nil else { return nil }
        let dir = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/GDWVault")
        return dir.appendingPathComponent("vault-snapshot.json")
    }

    private func infoAlert(_ title: String, _ message: String, warning: Bool = false) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = warning ? .warning : .informational
        alert.runModal()
    }

    private func copyPassword(connection: [String: Any]) {
        let name = connection["name"] as? String ?? "la conexión"
        TouchId.authorize(reason: "GDW Vault: copiar el password de \"\(name)\" al portapapeles.") { [weak self] granted in
            DispatchQueue.main.async {
                guard granted, let secret = self?.store.secretFor(connection: connection) else { return }
                AuthSession.shared.markSecretUsed(account: connection["keychain_account"] as? String ?? "")
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(secret, forType: .string)
                let alert = NSAlert()
                alert.messageText = "Password copiado al portapapeles"
                alert.informativeText = "Se borrará cuando copies otra cosa."
                alert.alertStyle = .informational
                alert.runModal()
            }
        }
    }

    @objc private func showAbout() {
        DiagnosticLogger.record("action_show_about", "\(uiState())")
        let alert = NSAlert()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Desarrollo"
        alert.messageText = "GDW Vault"
        alert.informativeText = """
        Versión \(version)

        Bóveda local para administrar conexiones y usar tus accesos desde macOS o asistentes compatibles con MCP.

        DATOS Y PROTECCIÓN
        • SQLite guarda grupos y metadatos de conexión.
        • El Llavero de macOS protege passwords y tokens.
        • Touch ID autoriza el acceso a secretos y otras acciones sensibles.

        INTEGRACIÓN
        • Servidor MCP local: gdw-vault --mcp
        • Importación de conexiones desde FileZilla.

        Los datos se guardan en esta Mac. La sincronización con iCloud está desactivada.

        Revisa «Seguridad y uso…» para conocer los límites y responsabilidades al conectar clientes MCP.

        Desarrollado por GDW · José Cruz Chávez
        """
        alert.alertStyle = .informational
        let linkRowHeight: CGFloat = 24
        let linksViewHeight = CGFloat(aboutLinks.count) * linkRowHeight - 2
        let linksView = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: linksViewHeight))
        for (index, link) in aboutLinks.enumerated() {
            let button = NSButton(title: link.title, target: self, action: #selector(openAboutLinkButton(_:)))
            button.frame = NSRect(
                x: 0,
                y: CGFloat(aboutLinks.count - index - 1) * linkRowHeight,
                width: 300,
                height: 22
            )
            button.isBordered = false
            button.alignment = .left
            button.tag = index
            button.attributedTitle = NSAttributedString(
                string: link.title,
                attributes: [
                    .foregroundColor: NSColor.linkColor,
                    .underlineStyle: NSUnderlineStyle.single.rawValue
                ]
            )
            linksView.addSubview(button)
        }
        alert.accessoryView = linksView
        alert.addButton(withTitle: "Cerrar")
        alert.runModal()
    }

    @objc private func showUsageNotice() {
        DiagnosticLogger.record("action_show_usage_notice", "\(uiState())")
        UsageNotice.presentForReview()
    }

    @objc private func openAboutLinkButton(_ sender: NSButton) {
        guard aboutLinks.indices.contains(sender.tag) else {
            assertionFailure("Índice de enlace inválido en Acerca de")
            return
        }
        openAboutLink(aboutLinks[sender.tag].address)
    }

    private func openAboutLink(_ address: String) {
        guard let url = URL(string: address), NSWorkspace.shared.open(url) else {
            let alert = NSAlert()
            alert.messageText = "No se pudo abrir el enlace"
            alert.informativeText = address
            alert.alertStyle = .warning
            alert.runModal()
            return
        }
    }
}
