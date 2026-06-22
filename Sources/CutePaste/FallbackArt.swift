import AppKit

/// Emoji placeholder art so the app is fun and visible before the user
/// supplies real sprites. Draws a big character emoji with a small action
/// badge in the corner.
enum FallbackArt {

    static func image(action: ClipAction, character: String, size: NSSize) -> NSImage {
        let base = baseEmoji(for: character)
        let image = NSImage(size: size)
        image.lockFocus()

        drawEmoji(base, fontSize: size.height * 0.62,
                  center: NSPoint(x: size.width * 0.5, y: size.height * 0.46))
        drawEmoji(action.emoji, fontSize: size.height * 0.34,
                  center: NSPoint(x: size.width * 0.74, y: size.height * 0.74))

        image.unlockFocus()
        return image
    }

    private static func drawEmoji(_ emoji: String, fontSize: CGFloat, center: NSPoint) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize)
        ]
        let str = NSAttributedString(string: emoji, attributes: attrs)
        let bounds = str.size()
        str.draw(at: NSPoint(x: center.x - bounds.width / 2,
                             y: center.y - bounds.height / 2))
    }

    private static func baseEmoji(for character: String) -> String {
        switch character.lowercased() {
        case "cat": return "🐱"
        case "dog": return "🐶"
        case "fox": return "🦊"
        case "bear": return "🐻"
        case "bunny", "rabbit": return "🐰"
        default: return "🐱"
        }
    }
}
