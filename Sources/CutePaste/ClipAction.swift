import Foundation

/// The three clipboard actions we react to.
enum ClipAction: CaseIterable {
    case cut, copy, paste

    /// Folder name used to look up sprite frames on disk.
    var folderName: String {
        switch self {
        case .cut: return "cut"
        case .copy: return "copy"
        case .paste: return "paste"
        }
    }

    var title: String {
        switch self {
        case .cut: return "Cut"
        case .copy: return "Copy"
        case .paste: return "Paste"
        }
    }

    /// Emoji used by the placeholder art when no sprites are present.
    var emoji: String {
        switch self {
        case .cut: return "✂️"
        case .copy: return "💕"
        case .paste: return "📋"
        }
    }
}
