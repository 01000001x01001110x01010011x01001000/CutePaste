import AppKit
import ApplicationServices
import IOKit.hid

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private let library = SpriteLibrary()
    private lazy var overlay = OverlayController(library: library)
    private let monitor = EventTapMonitor()

    private let characterKey = "selectedCharacter"
    private var currentCharacter: String {
        get { UserDefaults.standard.string(forKey: characterKey) ?? "cat" }
        set { UserDefaults.standard.set(newValue, forKey: characterKey) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        overlay.characterProvider = { [weak self] in self?.currentCharacter ?? "cat" }
        buildStatusItem()
        startMonitoring()
    }

    // MARK: - Monitoring

    private func startMonitoring() {
        monitor.onAction = { [weak self] action in
            Self.writeStatus("action detected -> \(action.title)")
            self?.overlay.play(action)
        }

        Self.writeStatus("launch: AXTrusted=\(AXIsProcessTrusted()) inputMonitoring=\(Self.inputMonitoringGranted)")

        if monitor.start() {
            Self.writeStatus("event tap started OK")
            return
        }

        // Tap creation failed. A keyboard CGEventTap needs BOTH Accessibility
        // and Input Monitoring on modern macOS. Prompt for whichever is missing,
        // then poll until granted (System Settings changes don't notify us).
        Self.writeStatus("event tap FAILED — prompting (AX + Input Monitoring)")
        promptForAccessibility()
        requestInputMonitoring()
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            Self.writeStatus("retry: AXTrusted=\(AXIsProcessTrusted()) inputMonitoring=\(Self.inputMonitoringGranted)")
            if self.monitor.start() {
                Self.writeStatus("event tap started OK (after grant)")
                timer.invalidate()
            }
        }
    }

    /// Whether Input Monitoring (listen-event) access is granted.
    static var inputMonitoringGranted: Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    /// Triggers the Input Monitoring permission prompt / adds us to the list.
    private func requestInputMonitoring() {
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    /// Appends a timestamped status line to /tmp/cutepaste-status.txt for debugging.
    static func writeStatus(_ message: String) {
        let line = "\(Date()): \(message)\n"
        let url = URL(fileURLWithPath: "/tmp/cutepaste-status.txt")
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(line.data(using: .utf8)!)
            try? handle.close()
        } else {
            try? line.data(using: .utf8)!.write(to: url)
        }
    }

    private func promptForAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    // MARK: - Menu bar

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🐾"
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        let header = NSMenuItem(title: "CutePaste", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        // Test triggers (handy before/without granting Accessibility).
        let testHeader = NSMenuItem(title: "Test animation", action: nil, keyEquivalent: "")
        testHeader.isEnabled = false
        menu.addItem(testHeader)
        for action in ClipAction.allCases {
            let item = NSMenuItem(title: "  \(action.emoji)  \(action.title)",
                                  action: #selector(testAction(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = action.title
            menu.addItem(item)
        }
        menu.addItem(.separator())

        // Character picker.
        let charItem = NSMenuItem(title: "Character", action: nil, keyEquivalent: "")
        let charMenu = NSMenu()
        for name in library.availableCharacters() {
            let item = NSMenuItem(title: name.capitalized,
                                  action: #selector(selectCharacter(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = name
            item.state = (name == currentCharacter) ? .on : .off
            charMenu.addItem(item)
        }
        charItem.submenu = charMenu
        menu.addItem(charItem)

        addItem(to: menu, title: "Open Sprites Folder…", selector: #selector(openSpritesFolder))
        addItem(to: menu, title: "Reload Sprites", selector: #selector(reloadSprites))
        menu.addItem(.separator())
        addItem(to: menu, title: "Open Accessibility Settings…", selector: #selector(openAccessibility))
        addItem(to: menu, title: "Quit CutePaste", selector: #selector(quit), key: "q")

        statusItem.menu = menu
    }

    private func addItem(to menu: NSMenu, title: String, selector: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    // MARK: - Actions

    @objc private func testAction(_ sender: NSMenuItem) {
        guard let title = sender.representedObject as? String,
              let action = ClipAction.allCases.first(where: { $0.title == title }) else { return }
        overlay.play(action)
    }

    @objc private func selectCharacter(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String else { return }
        currentCharacter = name
        rebuildMenu()
    }

    @objc private func openSpritesFolder() {
        let dir = library.ensureUserDirectory()
        NSWorkspace.shared.open(dir)
    }

    @objc private func reloadSprites() {
        rebuildMenu()
    }

    @objc private func openAccessibility() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}
