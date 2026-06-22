import AppKit

/// Shows a transparent, click-through window at the mouse cursor and plays the
/// character's animation for an action.
///
/// Only one animation is shown at a time: a new action immediately cancels and
/// removes the current one, so rapid cut/copy/paste always shows the latest.
final class OverlayController {

    let library: SpriteLibrary
    var characterProvider: () -> String = { "cat" }

    private var currentWindow: NSWindow?
    private var currentView: SpriteView?

    private let overlaySize = NSSize(width: 120, height: 120)

    init(library: SpriteLibrary) {
        self.library = library
    }

    func play(_ action: ClipAction) {
        let character = characterProvider()
        let animation = library.animation(character: character, action: action)
            ?? SpriteAnimation(
                frames: [FallbackArt.image(action: action, character: character, size: overlaySize)],
                durations: [0.85]
            )

        // Replace any in-flight animation with this one.
        dismissCurrent()

        let mouse = NSEvent.mouseLocation
        // Anchor a little above the cursor so the character doesn't hide it.
        let origin = NSPoint(x: mouse.x - overlaySize.width / 2,
                             y: mouse.y - overlaySize.height / 2 + 22)

        let window = NSWindow(
            contentRect: NSRect(origin: origin, size: overlaySize),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        let spriteView = SpriteView(frame: NSRect(origin: .zero, size: overlaySize))
        spriteView.animation = animation
        window.contentView = spriteView

        window.orderFrontRegardless()
        currentWindow = window
        currentView = spriteView

        spriteView.play { [weak self, weak window] in
            guard let self, let window else { return }
            // Only tear down if this is still the current overlay.
            if self.currentWindow === window {
                window.orderOut(nil)
                self.currentWindow = nil
                self.currentView = nil
            }
        }
    }

    /// Cancels and hides the current overlay immediately, if any.
    private func dismissCurrent() {
        currentView?.cancel()
        currentWindow?.orderOut(nil)
        currentWindow = nil
        currentView = nil
    }
}
