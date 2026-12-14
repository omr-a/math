import AppKit
import SwiftUI

enum HUDKind { case volume, brightness, mute, playPause, next, previous }

final class HUDModel: ObservableObject {
    @Published var kind: HUDKind = .volume
    @Published var value: Double = 0
    @Published var visible = false
}

/// One borderless panel, created lazily and only ordered in while visible.
final class HUDController {
    static let shared = HUDController()
    private let model = HUDModel()
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?

    func show(_ kind: HUDKind, value: Double = 0, sticky: Bool = false) {
        ensurePanel()
        model.kind = kind
        model.value = value
        hideWork?.cancel()
        if !model.visible {
            position()
            panel?.orderFrontRegardless()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { model.visible = true }
        }
        if !sticky { scheduleHide(after: 1.1) }
    }

    func release() { scheduleHide(after: 0.8) }

    private func scheduleHide(after s: Double) {
        hideWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            withAnimation(.easeIn(duration: 0.22)) { self.model.visible = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                if !self.model.visible { self.panel?.orderOut(nil) }
            }
        }
        hideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: w)
    }

    private func ensurePanel() {
        guard panel == nil else { return }
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 260, height: 76),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .statusBar
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        p.contentView = NSHostingView(rootView: HUDView(model: model))
        panel = p
    }

    private func position() {
        guard let p = panel, let s = NSScreen.main else { return }
        let f = s.visibleFrame
        p.setFrameOrigin(NSPoint(x: f.midX - p.frame.width / 2, y: f.maxY - p.frame.height + 6))
    }
}

struct HUDView: View {
    @ObservedObject var model: HUDModel

    private var isSlider: Bool { model.kind == .volume || model.kind == .brightness || model.kind == .mute }

    var body: some View {
        Group {
            if isSlider {
                HStack(spacing: 12) {
                    icon.frame(width: 26)
                    Capsule().fill(Color.primary.opacity(0.16))
                        .frame(height: 6)
                        .overlay(alignment: .leading) {
                            GeometryReader { g in
                                Capsule().fill(Color.primary.opacity(0.92))
                                    .frame(width: max(6, g.size.width * model.value))
                            }
                        }
                }
                .padding(.horizontal, 20)
                .frame(width: 244, height: 54)
            } else {
                icon.frame(width: 96, height: 54)
            }
        }
        .glass(in: Capsule())
        .shadow(color: .black.opacity(0.16), radius: 16, y: 6)
        .scaleEffect(model.visible ? 1 : 0.9)
        .opacity(model.visible ? 1 : 0)
        .frame(width: 260, height: 76)
    }

    @ViewBuilder private var icon: some View {
        switch model.kind {
        case .volume: Image(systemName: "speaker.wave.3.fill", variableValue: model.value).font(.system(size: 17, weight: .semibold))
        case .brightness: Image(systemName: "sun.max.fill").font(.system(size: 17, weight: .semibold))
        case .mute: Image(systemName: "speaker.slash.fill").font(.system(size: 17, weight: .semibold))
        case .playPause: Image(systemName: "playpause.fill").font(.system(size: 20, weight: .semibold))
        case .next: Image(systemName: "forward.fill").font(.system(size: 20, weight: .semibold))
        case .previous: Image(systemName: "backward.fill").font(.system(size: 20, weight: .semibold))
        }
    }
}
