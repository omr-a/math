import AppKit
import CoreAudio
import AudioToolbox

private typealias DSGet = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
private typealias DSSet = @convention(c) (UInt32, Float) -> Int32

final class SystemControl {
    static let shared = SystemControl()

    private var dsGet: DSGet?
    private var dsSet: DSSet?
    private var askedAX = false

    private init() {
        if let h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW) {
            if let g = dlsym(h, "DisplayServicesGetBrightness") { dsGet = unsafeBitCast(g, to: DSGet.self) }
            if let s = dlsym(h, "DisplayServicesSetBrightness") { dsSet = unsafeBitCast(s, to: DSSet.self) }
        }
    }

    // MARK: Volume (CoreAudio)

    private func outputDevice() -> AudioDeviceID {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
        return id
    }

    private func volumeAddr() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    private func muteAddr() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    var volume: Float {
        var addr = volumeAddr()
        var v = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(outputDevice(), &addr, 0, nil, &size, &v) == noErr else { return 0.5 }
        return v
    }

    func setVolume(_ v: Float) {
        var addr = volumeAddr()
        var val = Float32(v)
        AudioObjectSetPropertyData(outputDevice(), &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &val)
    }

    var isMuted: Bool {
        var addr = muteAddr()
        let dev = outputDevice()
        guard AudioObjectHasProperty(dev, &addr) else { return false }
        var m = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &m) == noErr else { return false }
        return m != 0
    }

    func setMuted(_ on: Bool) {
        var addr = muteAddr()
        let dev = outputDevice()
        guard AudioObjectHasProperty(dev, &addr) else { return }
        var m = UInt32(on ? 1 : 0)
        AudioObjectSetPropertyData(dev, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &m)
    }

    func unmuteIfNeeded() { if isMuted { setMuted(false) } }

    @discardableResult
    func toggleMute() -> Bool {
        let m = !isMuted
        setMuted(m)
        return m
    }

    // MARK: Brightness (DisplayServices)

    private func display() -> CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var n: UInt32 = 0
        CGGetActiveDisplayList(8, &ids, &n)
        for i in 0..<Int(n) where CGDisplayIsBuiltin(ids[i]) != 0 { return ids[i] }
        return CGMainDisplayID()
    }

    var brightness: Float? {
        guard let g = dsGet else { return nil }
        var v: Float = 0
        return g(display(), &v) == 0 ? v : nil
    }

    func setBrightness(_ v: Float) { _ = dsSet?(display(), v) }

    // MARK: Media keys (needs Accessibility)

    private func media(_ key: Int) {
        if !AXIsProcessTrusted() && !askedAX {
            askedAX = true
            requestAccessibility()
        }
        func post(_ down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = (key << 16) | ((down ? 0xa : 0xb) << 8)
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags,
                               timestamp: 0, windowNumber: 0, context: nil,
                               subtype: 8, data1: data1, data2: -1)?
                .cgEvent?.post(tap: .cghidEventTap)
        }
        post(true); post(false)
    }

    func requestAccessibility() {
        let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    func perform(_ a: EdgeAction, hud: Bool) {
        switch a {
        case .none: break
        case .playPause: media(16); if hud { HUDController.shared.show(.playPause) }
        case .next: media(17); if hud { HUDController.shared.show(.next) }
        case .previous: media(18); if hud { HUDController.shared.show(.previous) }
        case .mute:
            let m = toggleMute()
            if hud { HUDController.shared.show(m ? .mute : .volume, value: m ? 0 : Double(volume)) }
        }
    }
}
