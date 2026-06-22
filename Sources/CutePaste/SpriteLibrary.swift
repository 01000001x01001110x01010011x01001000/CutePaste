import AppKit
import ImageIO
import UniformTypeIdentifiers

/// A loaded animation: frames plus how long each frame should show (seconds).
/// `durations` always has the same count as `frames`.
struct SpriteAnimation {
    let frames: [NSImage]
    let durations: [TimeInterval]

    /// Sum of all frame durations.
    var naturalDuration: TimeInterval { durations.reduce(0, +) }
}

/// Loads animation frames for a character + action from disk.
///
/// Lookup order for each character:
///   1. ~/Library/Application Support/CutePaste/Characters   (user-editable, no rebuild needed)
///   2. <App bundle>/Contents/Resources/Characters           (shipped defaults)
///
/// A character is a folder. Inside it, each action ("cut" / "copy" / "paste")
/// can be either:
///   • a sub-folder of image files (frame sequence, sorted by name), or
///   • a single file named "<action>.gif" / "<action>.png" (a GIF is expanded
///     into its frames automatically).
final class SpriteLibrary {

    private let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "apng", "heic", "tiff", "webp"]

    /// Default per-frame time for a PNG/image sequence (12 fps).
    private let sequenceFrameDuration: TimeInterval = 1.0 / 12.0

    /// Directory the user drops their own sprites into.
    var userCharactersDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("CutePaste/Characters", isDirectory: true)
    }

    /// All directories searched for characters, highest priority first.
    private var baseDirectories: [URL] {
        var dirs = [userCharactersDirectory]
        if let res = Bundle.main.resourceURL {
            dirs.append(res.appendingPathComponent("Characters", isDirectory: true))
        }
        return dirs
    }

    /// Character folder names found across all base directories. Always
    /// includes "cat" so the placeholder art has something to show.
    func availableCharacters() -> [String] {
        var names = Set<String>()
        let fm = FileManager.default
        for base in baseDirectories {
            guard let items = try? fm.contentsOfDirectory(
                at: base, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
            ) else { continue }
            for url in items {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                    names.insert(url.lastPathComponent)
                }
            }
        }
        names.insert("cat")
        return names.sorted()
    }

    /// Animation for the given character + action, or nil if none on disk.
    func animation(character: String, action: ClipAction) -> SpriteAnimation? {
        let fm = FileManager.default
        for base in baseDirectories {
            let charDir = base.appendingPathComponent(character, isDirectory: true)

            // 1. Action sub-folder of frames.
            let actionDir = charDir.appendingPathComponent(action.folderName, isDirectory: true)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: actionDir.path, isDirectory: &isDir), isDir.boolValue {
                if let anim = animationFromDirectory(actionDir) { return anim }
            }

            // 2. Single file: <action>.<ext>
            for ext in imageExtensions {
                let file = charDir.appendingPathComponent("\(action.folderName).\(ext)")
                if fm.fileExists(atPath: file.path) {
                    if let anim = animationFromFile(file) { return anim }
                }
            }
        }
        return nil
    }

    /// Creates the user sprites directory with a sample structure if needed.
    @discardableResult
    func ensureUserDirectory() -> URL {
        let fm = FileManager.default
        let root = userCharactersDirectory
        let sample = root.appendingPathComponent("cat", isDirectory: true)
        for action in ClipAction.allCases {
            try? fm.createDirectory(
                at: sample.appendingPathComponent(action.folderName, isDirectory: true),
                withIntermediateDirectories: true
            )
        }
        let readme = root.appendingPathComponent("README.txt")
        if !fm.fileExists(atPath: readme.path) {
            try? Self.dropInstructions.write(to: readme, atomically: true, encoding: .utf8)
        }
        return root
    }

    // MARK: - Loading helpers

    private func animationFromDirectory(_ dir: URL) -> SpriteAnimation? {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { return nil }

        let files = items
            .filter { imageExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }

        // A lone GIF in the folder is expanded into its frames (with its timing).
        if files.count == 1, ["gif", "apng"].contains(files[0].pathExtension.lowercased()) {
            return animationFromFile(files[0])
        }

        let frames = files.compactMap { NSImage(contentsOf: $0) }
        guard !frames.isEmpty else { return nil }
        let durations = Array(repeating: sequenceFrameDuration, count: frames.count)
        return SpriteAnimation(frames: frames, durations: durations)
    }

    private func animationFromFile(_ url: URL) -> SpriteAnimation? {
        let ext = url.pathExtension.lowercased()
        if ext == "gif" || ext == "apng" {
            if let anim = animatedFile(url) { return anim }
        }
        if let img = NSImage(contentsOf: url) {
            // A single still image: hold it briefly.
            return SpriteAnimation(frames: [img], durations: [0.85])
        }
        return nil
    }

    /// Expands an animated GIF/APNG into frames + per-frame delays via ImageIO.
    private func animatedFile(_ url: URL) -> SpriteAnimation? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let count = CGImageSourceGetCount(src)
        guard count > 0 else { return nil }

        var frames: [NSImage] = []
        var durations: [TimeInterval] = []
        for i in 0..<count {
            guard let cg = CGImageSourceCreateImageAtIndex(src, i, nil) else { continue }
            frames.append(NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)))
            durations.append(frameDelay(source: src, index: i))
        }
        guard !frames.isEmpty else { return nil }
        return SpriteAnimation(frames: frames, durations: durations)
    }

    /// Per-frame delay for a GIF/APNG frame, falling back to a sane default.
    private func frameDelay(source: CGImageSource, index: Int) -> TimeInterval {
        let fallback: TimeInterval = 0.1
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] else {
            return fallback
        }
        // GIF first, then APNG (PNG) dictionary.
        if let gif = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] {
            if let d = gif[kCGImagePropertyGIFUnclampedDelayTime] as? TimeInterval, d > 0 { return d }
            if let d = gif[kCGImagePropertyGIFDelayTime] as? TimeInterval, d > 0 { return d }
        }
        if let png = props[kCGImagePropertyPNGDictionary] as? [CFString: Any] {
            if let d = png[kCGImagePropertyAPNGUnclampedDelayTime] as? TimeInterval, d > 0 { return d }
            if let d = png[kCGImagePropertyAPNGDelayTime] as? TimeInterval, d > 0 { return d }
        }
        return fallback
    }

    static let dropInstructions = """
    CutePaste — your sprites go here.

    Structure:
      Characters/
        cat/
          cut/    -> frame images (001.png, 002.png, ...) OR a single cut.gif
          copy/   -> frame images OR a single copy.gif
          paste/  -> frame images OR a single paste.gif

    - Each character is a folder. Add as many as you like; they show up in the
      menu-bar "Character" submenu after you choose "Reload Sprites".
    - PNG with transparency looks best. Frames play in filename order.
    - A single animated GIF per action also works (it gets split into frames).
    - Recommended size: square, around 256x256 (it scales down near the cursor).

    After adding files, click the menu-bar icon -> Reload Sprites.
    """
}
