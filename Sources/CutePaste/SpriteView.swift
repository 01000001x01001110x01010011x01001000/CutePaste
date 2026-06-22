import AppKit

/// Plays an animation once — frames with their own timing, plus a pop-in,
/// a gentle upward float, and a fade-out. Total length is capped (see
/// `maxDuration`); longer source animations are sped up to fit.
///
/// `cancel()` stops everything immediately, so a fresh action can replace an
/// in-flight animation when the user copies/cuts/pastes in quick succession.
final class SpriteView: NSView {

    var animation: SpriteAnimation?

    /// Hard cap on how long any animation may play.
    private let maxDuration: TimeInterval = 2.0
    /// Floor so single-frame placeholders are on screen long enough to read.
    private let minDuration: TimeInterval = 0.85

    private let imageView = NSImageView()
    private var workItems: [DispatchWorkItem] = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        imageView.frame = bounds
        imageView.autoresizingMask = [.width, .height]
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        addSubview(imageView)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Stops all scheduled frame switches, animations, and the completion call.
    func cancel() {
        workItems.forEach { $0.cancel() }
        workItems.removeAll()
        imageView.layer?.removeAllAnimations()
    }

    func play(completion: @escaping () -> Void) {
        guard let animation, !animation.frames.isEmpty, let layer = imageView.layer else {
            completion()
            return
        }

        let frames = animation.frames
        let natural = max(animation.naturalDuration, 0.0001)

        // Cap playback at maxDuration: if the source is longer, scale time down
        // so every frame still shows but the whole thing finishes within 2s.
        let cappedPlayback = min(natural, maxDuration)
        let scale = cappedPlayback / natural
        let total = max(cappedPlayback, minDuration)

        imageView.image = frames[0]

        // Schedule each frame switch at its (scaled) start time.
        var elapsed: TimeInterval = 0
        for index in frames.indices {
            if index > 0 {
                let when = elapsed * scale
                let item = DispatchWorkItem { [weak self] in
                    self?.imageView.image = frames[index]
                }
                workItems.append(item)
                DispatchQueue.main.asyncAfter(deadline: .now() + when, execute: item)
            }
            elapsed += animation.durations[index]
        }

        addPresentationAnimations(to: layer, total: total)

        let done = DispatchWorkItem { completion() }
        workItems.append(done)
        DispatchQueue.main.asyncAfter(deadline: .now() + total, execute: done)
    }

    private func addPresentationAnimations(to layer: CALayer, total: TimeInterval) {
        // Scale pop on entrance.
        let pop = CAKeyframeAnimation(keyPath: "transform.scale")
        pop.values = [0.45, 1.15, 1.0]
        pop.keyTimes = [0.0, 0.6, 1.0]
        pop.duration = min(0.32, total)
        pop.timingFunction = CAMediaTimingFunction(name: .easeOut)

        // Gentle float upward across the whole life.
        let float = CABasicAnimation(keyPath: "transform.translation.y")
        float.fromValue = 0
        float.toValue = 30
        float.duration = total
        float.timingFunction = CAMediaTimingFunction(name: .easeOut)

        // Fade in fast, hold, fade out at the end.
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0.0, 1.0, 1.0, 0.0]
        fade.keyTimes = [0.0, 0.12, 0.68, 1.0]
        fade.duration = total
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false

        layer.add(pop, forKey: "pop")
        layer.add(float, forKey: "float")
        layer.add(fade, forKey: "fade")
    }
}
