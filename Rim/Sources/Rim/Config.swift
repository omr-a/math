import Foundation

enum EdgeAction: String, Codable, CaseIterable, Identifiable {
    case none, playPause, next, previous, mute
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "None"
        case .playPause: return "Play / Pause"
        case .next: return "Next Track"
        case .previous: return "Previous Track"
        case .mute: return "Mute"
        }
    }
}

struct Config: Codable, Equatable {
    var enabled = true
    // Firm press
    var requireFirmPress = true
    var threshold: Double = 60          // raw trackpad pressure units
    var calibrated = false
    var holdEnabled = false
    var holdMs: Double = 300
    // Edges
    var leftEnabled = true              // brightness
    var rightEnabled = true             // volume
    var bottomEnabled = true            // media
    var cornerEnabled = true            // top-right
    var edgeWidth: Double = 0.09        // fraction of pad width/height
    var sensitivity: Double = 1.0
    // Gestures
    var bottomLeft: EdgeAction = .previous
    var bottomMid: EdgeAction = .playPause
    var bottomRight: EdgeAction = .next
    var corner: EdgeAction = .mute
    // Feel
    var haptics = true
    var freezeCursor = true
    var showHUD = true
    var flipVertical = false
}

/// Lock-protected snapshot read by the trackpad thread.
final class ConfigBox {
    static let shared = ConfigBox()
    private let lock = NSLock()
    private var value = Config()
    func get() -> Config { lock.lock(); defer { lock.unlock() }; return value }
    func set(_ c: Config) { lock.lock(); value = c; lock.unlock() }
}

final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()
    private let key = "rim.config.v1"

    @Published var config: Config {
        didSet { persist() }
    }

    private init() {
        if let d = UserDefaults.standard.data(forKey: key),
           let c = try? JSONDecoder().decode(Config.self, from: d) {
            config = c
        } else {
            config = Config()
        }
        ConfigBox.shared.set(config)
    }

    private func persist() {
        ConfigBox.shared.set(config)
        if let d = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }
}
