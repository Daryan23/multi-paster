import Cocoa
import Carbon.HIToolbox

// MARK: - Konfiguration
let maxHistoryCount = 50          // Wie viele Einträge gemerkt werden
let pollInterval = 0.4            // Sekunden zwischen Zwischenablage-Prüfungen

// MARK: - Ein Eintrag der Historie (Text oder Bild)
final class ClipboardItem {
    enum Kind {
        case text(String)
        case image(NSImage, Data, NSPasteboard.PasteboardType)
    }
    let kind: Kind
    init(_ kind: Kind) { self.kind = kind }

    func isSame(as other: ClipboardItem) -> Bool {
        switch (kind, other.kind) {
        case let (.text(a), .text(b)): return a == b
        case let (.image(_, a, _), .image(_, b, _)): return a == b
        default: return false
        }
    }
}

// MARK: - Clipboard-Historie
final class ClipboardManager {
    static let shared = ClipboardManager()
    private(set) var history: [ClipboardItem] = []
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var ignoreNextChange = false

    func startMonitoring() {
        Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
    }

    private func checkPasteboard() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount

        if ignoreNextChange {
            ignoreNextChange = false
            return
        }

        guard let item = readItem(from: pb) else { return }
        insert(item)
    }

    private func readItem(from pb: NSPasteboard) -> ClipboardItem? {
        // Bild bevorzugen, wenn vorhanden
        let imageTypes: [NSPasteboard.PasteboardType] = [.png, .tiff]
        for type in imageTypes {
            if let data = pb.data(forType: type), let img = NSImage(data: data) {
                return ClipboardItem(.image(img, data, type))
            }
        }
        if let str = pb.string(forType: .string), !str.isEmpty {
            return ClipboardItem(.text(str))
        }
        return nil
    }

    private func insert(_ item: ClipboardItem) {
        history.removeAll { $0.isSame(as: item) }
        history.insert(item, at: 0)
        if history.count > maxHistoryCount {
            history.removeLast(history.count - maxHistoryCount)
        }
    }

    func clearHistory() {
        history.removeAll()
    }

    /// Setzt einen Eintrag in die Zwischenablage (ohne ihn erneut als neuen Eintrag zu werten)
    func copyToPasteboard(_ item: ClipboardItem) {
        ignoreNextChange = true
        let pb = NSPasteboard.general
        pb.clearContents()
        switch item.kind {
        case let .text(str):
            pb.setString(str, forType: .string)
        case let .image(_, data, type):
            pb.setData(data, forType: type)
        }
        lastChangeCount = pb.changeCount
        insert(item)
    }
}

// MARK: - Auswahl-Fenster
final class PickerWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private var tableView: NSTableView!
    private var items: [ClipboardItem] = []
    private var keyMonitor: Any?

    convenience init() {
        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 420),
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.level = .floating
        window.hidesOnDeactivate = true
        window.backgroundColor = NSColor.windowBackgroundColor
        window.isReleasedWhenClosed = false
        self.init(window: window)
        setupUI()
    }

    private let footerHeight: CGFloat = 30

    private func setupUI() {
        guard let window = window else { return }
        let content = window.contentView!

        // Fußzeile mit Tastenkürzeln (fest unten, getrennt von der Liste)
        let footer = NSVisualEffectView(frame: NSRect(x: 0, y: 0,
                                                      width: content.bounds.width,
                                                      height: footerHeight))
        footer.autoresizingMask = [.width]
        footer.material = .titlebar
        footer.blendingMode = .withinWindow
        footer.state = .active

        let separator = NSBox(frame: NSRect(x: 0, y: footerHeight - 1,
                                            width: content.bounds.width, height: 1))
        separator.boxType = .separator
        separator.autoresizingMask = [.width]
        footer.addSubview(separator)

        let hint = NSTextField(labelWithString: "↵  Einfügen      esc  Schließen      1–9  Direktwahl      ⌘⌫  Leeren")
        hint.font = NSFont.systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.alignment = .center
        hint.translatesAutoresizingMaskIntoConstraints = false
        footer.addSubview(hint)
        NSLayoutConstraint.activate([
            hint.centerXAnchor.constraint(equalTo: footer.centerXAnchor),
            hint.centerYAnchor.constraint(equalTo: footer.centerYAnchor)
        ])
        content.addSubview(footer)

        let scrollView = NSScrollView(frame: NSRect(x: 0, y: footerHeight,
                                                    width: content.bounds.width,
                                                    height: content.bounds.height - footerHeight))
        scrollView.autoresizingMask = [.width, .height]
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false

        tableView = NSTableView()
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.rowHeight = 56
        tableView.intercellSpacing = NSSize(width: 0, height: 2)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.doubleAction = #selector(pasteSelected)
        tableView.target = self

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("main"))
        column.width = 540
        tableView.addTableColumn(column)

        scrollView.documentView = tableView
        content.addSubview(scrollView)
    }

    func show() {
        items = ClipboardManager.shared.history
        tableView.reloadData()
        if !items.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
            tableView.scrollRowToVisible(0)
        }

        if let screen = NSScreen.main {
            let f = window!.frame
            let x = screen.frame.midX - f.width / 2
            let y = screen.frame.midY - f.height / 2
            window!.setFrameOrigin(NSPoint(x: x, y: y))
        }

        installKeyMonitor()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(tableView)
    }

    func hide() {
        removeKeyMonitor()
        window?.orderOut(nil)
    }

    // Tastatursteuerung über lokalen Event-Monitor (zuverlässig, egal wer First Responder ist)
    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            return self.handleKey(event)
        }
    }

    private func removeKeyMonitor() {
        if let m = keyMonitor {
            NSEvent.removeMonitor(m)
            keyMonitor = nil
        }
    }

    private func handleKey(_ event: NSEvent) -> NSEvent? {
        switch Int(event.keyCode) {
        case kVK_Escape:
            hide()
            return nil
        case kVK_Return, kVK_ANSI_KeypadEnter:
            pasteSelected()
            return nil
        case kVK_Delete where event.modifierFlags.contains(.command):
            // Cmd+Backspace = komplette Historie leeren
            ClipboardManager.shared.clearHistory()
            items = []
            tableView.reloadData()
            return nil
        case kVK_UpArrow, kVK_DownArrow:
            return event   // Standard-Navigation der Tabelle zulassen
        default:
            if let chars = event.charactersIgnoringModifiers,
               let num = Int(chars), num >= 1, num <= 9, num <= items.count {
                tableView.selectRowIndexes(IndexSet(integer: num - 1), byExtendingSelection: false)
                pasteSelected()
                return nil
            }
            return event
        }
    }

    @objc private func pasteSelected() {
        let row = tableView.selectedRow
        guard row >= 0, row < items.count else { return }
        let item = items[row]
        hide()
        ClipboardManager.shared.copyToPasteboard(item)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            simulatePaste()
        }
    }

    // NSTableView
    func numberOfRows(in tableView: NSTableView) -> Int { items.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("cell")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id

            let iv = NSImageView()
            iv.translatesAutoresizingMaskIntoConstraints = false
            iv.imageScaling = .scaleProportionallyUpOrDown
            cell.addSubview(iv)
            cell.imageView = iv

            let tf = NSTextField(labelWithString: "")
            tf.translatesAutoresizingMaskIntoConstraints = false
            tf.lineBreakMode = .byTruncatingTail
            tf.maximumNumberOfLines = 2
            tf.font = NSFont.systemFont(ofSize: 13)
            cell.addSubview(tf)
            cell.textField = tf

            NSLayoutConstraint.activate([
                iv.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 10),
                iv.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                iv.widthAnchor.constraint(equalToConstant: 44),
                iv.heightAnchor.constraint(equalToConstant: 44),
                tf.leadingAnchor.constraint(equalTo: iv.trailingAnchor, constant: 10),
                tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -12),
                tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }

        let numberPrefix = row < 9 ? "\(row + 1).  " : "    "
        switch items[row].kind {
        case let .text(str):
            cell.imageView?.image = nil
            let preview = str
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            cell.textField?.stringValue = numberPrefix + preview
        case let .image(img, _, _):
            cell.imageView?.image = img
            let px = Int(img.size.width)
            let py = Int(img.size.height)
            cell.textField?.stringValue = numberPrefix + "🖼️ Bild  (\(px)×\(py))"
        }
        return cell
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let rv = NSTableRowView()
        rv.isEmphasized = true
        return rv
    }
}

// MARK: - Paste simulieren (⌘V)
func simulatePaste() {
    let src = CGEventSource(stateID: .combinedSessionState)
    let vKey = CGKeyCode(kVK_ANSI_V)
    let cmdDown = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: true)
    cmdDown?.flags = .maskCommand
    let cmdUp = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: false)
    cmdUp?.flags = .maskCommand
    cmdDown?.post(tap: .cghidEventTap)
    cmdUp?.post(tap: .cghidEventTap)
}

// MARK: - Globaler Hotkey (⌘⇧V) via Carbon
final class HotKeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    let onTrigger: () -> Void

    init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
        register()
    }

    private func register() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: OSType(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        InstallEventHandler(GetApplicationEventTarget(), { (_, _, userData) -> OSStatus in
            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData!).takeUnretainedValue()
            manager.onTrigger()
            return noErr
        }, 1, &eventType, selfPtr, &eventHandler)

        let hotKeyID = EventHotKeyID(signature: OSType(0x4d505354), id: 1) // 'MPST'
        RegisterEventHotKey(UInt32(kVK_ANSI_V),
                            UInt32(cmdKey | shiftKey),
                            hotKeyID,
                            GetApplicationEventTarget(),
                            0,
                            &hotKeyRef)
    }
}

// MARK: - App
final class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var picker: PickerWindowController!
    var hotKey: HotKeyManager!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        ClipboardManager.shared.startMonitoring()
        picker = PickerWindowController()

        hotKey = HotKeyManager { [weak self] in
            self?.togglePicker()
        }

        setupStatusItem()
        promptForAccessibilityIfNeeded()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "📋"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Multi-Zwischenablage öffnen  (⌘⇧V)",
                                action: #selector(togglePicker), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Historie leeren",
                                action: #selector(clearHistory), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Beenden",
                                action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        statusItem.menu = menu
    }

    @objc private func togglePicker() {
        if picker.window?.isVisible == true {
            picker.hide()
        } else {
            picker.show()
        }
    }

    @objc private func clearHistory() {
        ClipboardManager.shared.clearHistory()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func promptForAccessibilityIfNeeded() {
        let trusted = AXIsProcessTrustedWithOptions(
            [kAXTrustedCheckOptionPrompt.takeRetainedValue(): true] as CFDictionary)
        if !trusted {
            NSLog("Bitte Bedienungshilfen-Zugriff in den Systemeinstellungen erteilen (für automatisches Einfügen).")
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
