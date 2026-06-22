import AppKit

// Entry point. Runs as a menu-bar agent (no dock icon, no main window).
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
