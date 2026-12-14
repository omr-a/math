import AppKit

enum Zone { case left, right, bottom, corner }

struct LiveState {
    var touching = false
    var x = 0.0
    var y = 0.0
    var pressure = 0.0
    var zone: Zone? = nil
    var sliding = false
}

enum Haptics {
    static func tick(_ p: NSHapticFeedbackManager.FeedbackPattern) {
        NSHapticFeedbackManager.defaultPerformer.perform(p, performanceTime: .now)
    }
}

/// Runs on the trackpad's own thread. Idle cost: one loop over <=5 touches per frame,
/// and nothing at all when no finger is on the pad.
final class GestureEngine {
    static let shared = GestureEngine()

    var liveEnabled = false
    var onLive: ((LiveState) -> Void)?

    private enum Phase { case idle, armed, sliding, spent, blocked }
    private var phase = Phase.idle
    private var zone = Zone.left
    private var downX: Float = 0
    private var downY: Float = 0
    private var startY: Float = 0
    private var startValue: Float = 0
    private var lastValue: Float = 0
    private var firmAt: Double = -1
    private var lastLiveTS: Double = 0
    private var wasTouching = false

    // Coalescing of system writes onto the main thread
    private let lock = NSLock()
    private var pending: Float?
    private var pendingZone = Zone.right
    private var scheduled = false
    private var lastStep = -1          // main thread only

    func process(_ touches: UnsafeBufferPointer<MTTouch>) {
        var count = 0
        var first = -1
        var maxP: Int32 = 0
        for i in 0..<touches.count {
            let s = touches[i].state
            if s == 3 || s == 4 {
                count += 1
                if first < 0 { first = i }
                if touches[i].pressure > maxP { maxP = touches[i].pressure }
            }
        }
        if count == 0 { lifted(); return }

        let cfg = ConfigBox.shared.get()
        let t = touches[first]
        let x = t.normalized.pos.x
        var y = t.normalized.pos.y
        if cfg.flipVertical { y = 1 - y }
        let p = Float(maxP)
        wasTouching = true

        if count > 1 {
            // two fingers = scrolling / palm: never start, abort if running
            if phase == .sliding { finishSlide() }
            phase = .blocked
        } else if phase == .idle {
            if cfg.enabled, let z = classify(x, y, cfg) {
                zone = z; downX = x; downY = y; firmAt = -1; phase = .armed
            } else {
                phase = .blocked
            }
        }

        if phase == .armed {
            stepArmed(cfg, t.timestamp, x, y, p)
        } else if phase == .sliding {
            stepSlide(cfg, y)
        }

        if liveEnabled && t.timestamp - lastLiveTS > 0.025 {
            lastLiveTS = t.timestamp
            let active = phase == .armed || phase == .sliding || phase == .spent
            post(LiveState(touching: true, x: Double(x), y: Double(y), pressure: Double(p),
                           zone: active ? zone : nil, sliding: phase == .sliding))
        }
    }

    // MARK: - Phases

    private func lifted() {
        if phase == .sliding { finishSlide() }
        phase = .idle
        firmAt = -1
        if wasTouching {
            wasTouching = false
            if liveEnabled { post(LiveState()) }
        }
    }

    private func classify(_ x: Float, _ y: Float, _ c: Config) -> Zone? {
        let w = Float(c.edgeWidth)
        if c.cornerEnabled && x > 1 - w * 1.6 && y > 1 - w * 1.6 { return .corner }
        if c.rightEnabled && x > 1 - w { return .right }
        if c.leftEnabled && x < w { return .left }
        if c.bottomEnabled && y < w { return .bottom }
        return nil
    }

    private func stepArmed(_ cfg: Config, _ ts: Double, _ x: Float, _ y: Float, _ p: Float) {
        let moved = hypot(x - downX, y - downY)
        let firm = !cfg.requireFirmPress || p >= Float(cfg.threshold)
        if !firm {
            if moved > 0.15 { phase = .blocked }   // wandered off before pressing
            return
        }
        if firmAt < 0 { firmAt = ts }
        if cfg.holdEnabled {
            if moved > 0.04 { phase = .blocked; return }
            if ts - firmAt < cfg.holdMs / 1000 { return }
        }
        begin(cfg, x, y)
    }

    private func begin(_ cfg: Config, _ x: Float, _ y: Float) {
        switch zone {
        case .bottom:
            let a = x < 0.34 ? cfg.bottomLeft : (x < 0.66 ? cfg.bottomMid : cfg.bottomRight)
            phase = .spent
            fire(a, cfg)
        case .corner:
            phase = .spent
            fire(cfg.corner, cfg)
        case .left, .right:
            let z = zone
            let v: Float? = z == .right ? SystemControl.shared.volume : SystemControl.shared.brightness
            guard let value = v else { phase = .blocked; return }
            startValue = value; lastValue = value; startY = y
            phase = .sliding
            DispatchQueue.main.async { [self] in
                lastStep = Int((value * 16).rounded())
                if cfg.freezeCursor { CGAssociateMouseAndMouseCursorPosition(0) }
                if cfg.haptics { Haptics.tick(.generic) }
                if z == .right { SystemControl.shared.unmuteIfNeeded() }
                if cfg.showHUD {
                    HUDController.shared.show(z == .right ? .volume : .brightness, value: Double(value), sticky: true)
                }
            }
        }
    }

    private func stepSlide(_ cfg: Config, _ y: Float) {
        let v = min(1, max(0, startValue + (y - startY) * 1.25 * Float(cfg.sensitivity)))
        if abs(v - lastValue) < 0.002 { return }
        lastValue = v
        lock.lock()
        pending = v
        pendingZone = zone
        let need = !scheduled
        scheduled = true
        lock.unlock()
        if need { DispatchQueue.main.async { [self] in drain() } }
    }

    private func drain() {
        lock.lock()
        let v = pending; let z = pendingZone
        pending = nil; scheduled = false
        lock.unlock()
        guard let value = v else { return }
        let cfg = ConfigBox.shared.get()
        if z == .right { SystemControl.shared.setVolume(value) } else { SystemControl.shared.setBrightness(value) }
        if cfg.showHUD {
            HUDController.shared.show(z == .right ? .volume : .brightness, value: Double(value), sticky: true)
        }
        let step = Int((value * 16).rounded())
        if step != lastStep {
            lastStep = step
            if cfg.haptics { Haptics.tick(step == 0 || step == 16 ? .levelChange : .alignment) }
        }
    }

    private func finishSlide() {
        DispatchQueue.main.async {
            CGAssociateMouseAndMouseCursorPosition(1)
            HUDController.shared.release()
        }
    }

    private func fire(_ a: EdgeAction, _ cfg: Config) {
        DispatchQueue.main.async {
            if cfg.haptics { Haptics.tick(.levelChange) }
            SystemControl.shared.perform(a, hud: cfg.showHUD)
        }
    }

    private func post(_ s: LiveState) {
        DispatchQueue.main.async { [weak self] in self?.onLive?(s) }
    }
}
