import SwiftUI
import AppKit
import ServiceManagement

enum Page: String, CaseIterable, Identifiable {
    case overview = "Overview", firm = "Firm Press", edges = "Edges"
    case gestures = "Gestures", feel = "Feel", general = "General"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .overview: return "rectangle.grid.2x2.fill"
        case .firm: return "hand.tap.fill"
        case .edges: return "slider.horizontal.3"
        case .gestures: return "hand.draw.fill"
        case .feel: return "waveform"
        case .general: return "gearshape.fill"
        }
    }
    var color: Color {
        switch self {
        case .overview: return .indigo
        case .firm: return .green
        case .edges: return .orange
        case .gestures: return .pink
        case .feel: return .red
        case .general: return .gray
        }
    }
}

struct IconTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 24
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
    }
}

struct RootView: View {
    @State private var page: Page? = .overview

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                ForEach(Page.allCases) { p in
                    Label { Text(p.rawValue) } icon: { IconTile(symbol: p.symbol, color: p.color) }
                        .tag(p)
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 220)
        } detail: {
            switch page ?? .overview {
            case .overview: OverviewPage()
            case .firm: FirmPage()
            case .edges: EdgesPage()
            case .gestures: GesturesPage()
            case .feel: FeelPage()
            case .general: GeneralPage()
            }
        }
        .frame(minWidth: 760, minHeight: 540)
    }
}

// MARK: - Overview

struct OverviewPage: View {
    @ObservedObject var s = SettingsStore.shared
    @ObservedObject var live = LiveModel.shared

    private var subtitle: String {
        let st = live.state
        if st.sliding { return st.zone == .right ? "Adjusting volume" : "Adjusting brightness" }
        if !s.config.enabled { return "Paused" }
        return s.config.requireFirmPress ? "Press firmly on an edge, then slide" : "Slide along an edge"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack(spacing: 14) {
                    IconTile(symbol: "hand.point.up.left.fill", color: .indigo, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Rim").font(.title.weight(.semibold))
                        Text(subtitle).font(.callout).foregroundStyle(.secondary)
                            .contentTransition(.opacity)
                    }
                    Spacer()
                    Toggle("", isOn: $s.config.enabled).labelsHidden().toggleStyle(.switch)
                }

                if !s.config.calibrated { CalibrateCard() }

                TrackpadPreview(cfg: s.config, live: live.state)
                    .aspectRatio(1.35, contentMode: .fit)
                    .frame(maxWidth: 560)
            }
            .padding(28)
            .frame(maxWidth: .infinity)
        }
    }
}

struct CalibrateCard: View {
    @ObservedObject var live = LiveModel.shared
    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: "hand.tap.fill", color: .green, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("Calibrate your firm press").font(.headline)
                Text(live.calibrating
                     ? "Press firmly in the middle of the trackpad… \(live.secondsLeft)s"
                     : "Takes five seconds and makes slides ignore light brushes from your palm.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button(live.calibrating ? "Listening…" : "Calibrate") { live.calibrate() }
                .disabled(live.calibrating)
        }
        .padding(14)
        .glass(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct TrackpadPreview: View {
    let cfg: Config
    let live: LiveState

    private func strip(_ c: Color, _ icon: String, active: Bool) -> some View {
        ZStack {
            Rectangle().fill(c.opacity(active ? 0.55 : 0.2))
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundStyle(c)
        }
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let ew = CGFloat(cfg.edgeWidth)
            let firm = cfg.requireFirmPress ? live.pressure >= cfg.threshold : live.touching
            ZStack {
                if cfg.bottomEnabled {
                    strip(.purple, "playpause.fill", active: live.zone == .bottom)
                        .frame(width: w, height: h * ew)
                        .position(x: w / 2, y: h - h * ew / 2)
                }
                if cfg.leftEnabled {
                    strip(.orange, "sun.max.fill", active: live.zone == .left && live.sliding)
                        .frame(width: w * ew, height: h)
                        .position(x: w * ew / 2, y: h / 2)
                }
                if cfg.rightEnabled {
                    strip(.blue, "speaker.wave.2.fill", active: live.zone == .right && live.sliding)
                        .frame(width: w * ew, height: h)
                        .position(x: w - w * ew / 2, y: h / 2)
                }
                if cfg.cornerEnabled {
                    strip(.red, "speaker.slash.fill", active: live.zone == .corner)
                        .frame(width: w * ew * 1.6, height: h * ew * 1.6)
                        .position(x: w - w * ew * 0.8, y: h * ew * 0.8)
                }
                if live.touching {
                    Circle()
                        .fill(firm ? Color.green : Color.white.opacity(0.75))
                        .frame(width: 26, height: 26)
                        .overlay(Circle().stroke(Color.black.opacity(0.15), lineWidth: 1))
                        .position(x: CGFloat(live.x) * w, y: (1 - CGFloat(live.y)) * h)
                }
            }
            .frame(width: w, height: h)
            .background(Color.primary.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.primary.opacity(0.1), lineWidth: 1))
        }
    }
}

// MARK: - Firm Press

struct PressureMeter: View {
    let value: Double
    let threshold: Double
    private let scale = 200.0
    var body: some View {
        GeometryReader { g in
            let firm = value >= threshold
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.1))
                Capsule().fill(firm ? Color.green : Color.gray)
                    .frame(width: max(8, g.size.width * min(1, value / scale)))
                Rectangle().fill(Color.primary.opacity(0.5))
                    .frame(width: 1.5)
                    .offset(x: g.size.width * min(1, threshold / scale))
            }
        }
        .frame(height: 10)
    }
}

struct FirmPage: View {
    @ObservedObject var s = SettingsStore.shared
    @ObservedObject var live = LiveModel.shared

    var body: some View {
        let firm = live.state.pressure >= s.config.threshold
        Form {
            Section {
                Toggle("Require a firm press to start", isOn: $s.config.requireFirmPress)
                Text("Press down on an edge until you feel a tick, then slide. A hand brushing the pad while you type is ignored.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Firmness") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Press anywhere on the trackpad to test")
                        Spacer()
                        Text(firm ? "Firm ✓" : "Light")
                            .font(.callout.weight(.medium))
                            .foregroundStyle(firm ? Color.green : Color.secondary)
                    }
                    PressureMeter(value: live.state.pressure, threshold: s.config.threshold)
                }
                LabeledContent("Threshold") {
                    Slider(value: $s.config.threshold, in: 10...180).frame(width: 220)
                }
                LabeledContent(s.config.calibrated ? "Calibrated" : "Not calibrated yet") {
                    Button(live.calibrating ? "Listening… \(live.secondsLeft)s" : "Calibrate") { live.calibrate() }
                        .disabled(live.calibrating)
                }
            }
            .disabled(!s.config.requireFirmPress)
            Section("Hold") {
                Toggle("Also hold still before sliding", isOn: $s.config.holdEnabled)
                LabeledContent("Hold time") {
                    HStack {
                        Slider(value: $s.config.holdMs, in: 100...800, step: 50).frame(width: 200)
                        Text("\(Int(s.config.holdMs)) ms").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                .disabled(!s.config.holdEnabled)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Edges / Gestures / Feel

struct EdgesPage: View {
    @ObservedObject var s = SettingsStore.shared
    var body: some View {
        Form {
            Section("Edges") {
                Toggle("Left edge — Brightness", isOn: $s.config.leftEnabled)
                Toggle("Right edge — Volume", isOn: $s.config.rightEnabled)
                Toggle("Bottom edge — Media", isOn: $s.config.bottomEnabled)
                Toggle("Top-right corner", isOn: $s.config.cornerEnabled)
            }
            Section("Size & Speed") {
                LabeledContent("Edge width") {
                    Slider(value: $s.config.edgeWidth, in: 0.05...0.16).frame(width: 220)
                }
                LabeledContent("Sensitivity") {
                    HStack {
                        Slider(value: $s.config.sensitivity, in: 0.5...2).frame(width: 200)
                        Text(String(format: "%.1f×", s.config.sensitivity)).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct GesturesPage: View {
    @ObservedObject var s = SettingsStore.shared

    private func picker(_ title: String, _ b: Binding<EdgeAction>) -> some View {
        Picker(title, selection: b) {
            ForEach(EdgeAction.allCases) { Text($0.title).tag($0) }
        }
    }

    var body: some View {
        Form {
            Section("Bottom edge") {
                picker("Left third", $s.config.bottomLeft)
                picker("Middle", $s.config.bottomMid)
                picker("Right third", $s.config.bottomRight)
            }
            Section("Corner") {
                picker("Top-right", $s.config.corner)
            }
            Section {
                Text("Media actions send the system media keys, so they control whichever app is playing.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct FeelPage: View {
    @ObservedObject var s = SettingsStore.shared
    var body: some View {
        Form {
            Section {
                Toggle("Haptic ticks", isOn: $s.config.haptics)
                Toggle("Freeze the cursor while sliding", isOn: $s.config.freezeCursor)
                Toggle("Show on-screen display", isOn: $s.config.showHUD)
            }
            Section("Trackpad") {
                Toggle("Flip vertical axis", isOn: $s.config.flipVertical)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - General

struct GeneralPage: View {
    @State private var launch = SMAppService.mainApp.status == .enabled
    @State private var trusted = AXIsProcessTrusted()

    var body: some View {
        Form {
            Section {
                Toggle("Open at login", isOn: Binding(
                    get: { launch },
                    set: { v in
                        do {
                            if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {}
                        launch = SMAppService.mainApp.status == .enabled
                    }))
            }
            Section("Permissions") {
                LabeledContent("Accessibility (media keys)") {
                    if trusted {
                        Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Grant Access…") { SystemControl.shared.requestAccessibility() }
                    }
                }
                Text("Volume and brightness work without any permission. Accessibility is only needed for play/pause and track skipping.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Version", value: "1.0")
                Button("Quit Rim") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            trusted = AXIsProcessTrusted()
        }
    }
}
