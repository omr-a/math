import Foundation

/// Live trackpad feed for the settings window. Only active while the window is open.
final class LiveModel: ObservableObject {
    static let shared = LiveModel()

    @Published var state = LiveState()
    @Published var calibrating = false
    @Published var secondsLeft = 0
    private var peak = 0.0
    private var timer: Timer?

    func start() {
        GestureEngine.shared.onLive = { [weak self] st in self?.receive(st) }
        GestureEngine.shared.liveEnabled = true
    }

    func stop() {
        GestureEngine.shared.liveEnabled = false
        GestureEngine.shared.onLive = nil
        timer?.invalidate()
        calibrating = false
        state = LiveState()
    }

    private func receive(_ st: LiveState) {
        state = st
        if calibrating { peak = max(peak, st.pressure) }
    }

    func calibrate() {
        guard !calibrating else { return }
        peak = 0
        calibrating = true
        secondsLeft = 5
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
            guard let self else { t.invalidate(); return }
            self.secondsLeft -= 1
            if self.secondsLeft <= 0 { t.invalidate(); self.finishCalibration() }
        }
    }

    private func finishCalibration() {
        calibrating = false
        if peak > 8 {
            SettingsStore.shared.config.threshold = max(15, (peak * 0.55).rounded())
            SettingsStore.shared.config.calibrated = true
        }
    }
}
