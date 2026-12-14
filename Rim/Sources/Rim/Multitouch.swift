import Foundation

// Layout of the private MultitouchSupport touch record.
struct MTPoint { var x: Float; var y: Float }
struct MTVector { var pos: MTPoint; var vel: MTPoint }
struct MTTouch {
    var frame: Int32
    var timestamp: Double
    var identifier: Int32
    var state: Int32            // 3/4 = finger on surface
    var fingerId: Int32
    var handId: Int32
    var normalized: MTVector    // pos.x / pos.y in 0...1, y=0 is the bottom edge
    var size: Float
    var pressure: Int32         // force / zTotal
    var angle: Float
    var majorAxis: Float
    var minorAxis: Float
    var absolute: MTVector
    var field14: Int32
    var field15: Int32
    var density: Float
}

/// Thin dlopen wrapper: no linking against private frameworks, so the app
/// still launches (and just disables itself) if Apple ever removes it.
final class Multitouch {
    static let shared = Multitouch()

    typealias Callback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<MTTouch>?, Int32, Double, Int32) -> Int32
    private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias Register = @convention(c) (UnsafeMutableRawPointer, Callback) -> Void
    private typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
    private typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Void

    private var list: CFArray?
    private var devices: [UnsafeMutableRawPointer] = []
    private var unregister: Register?
    private var stopFn: Stop?

    @discardableResult
    func start() -> Bool {
        stop()
        guard let h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW),
              let c = dlsym(h, "MTDeviceCreateList"),
              let r = dlsym(h, "MTRegisterContactFrameCallback"),
              let u = dlsym(h, "MTUnregisterContactFrameCallback"),
              let s = dlsym(h, "MTDeviceStart"),
              let t = dlsym(h, "MTDeviceStop")
        else { return false }

        let create = unsafeBitCast(c, to: CreateList.self)
        let register = unsafeBitCast(r, to: Register.self)
        let startFn = unsafeBitCast(s, to: Start.self)
        unregister = unsafeBitCast(u, to: Register.self)
        stopFn = unsafeBitCast(t, to: Stop.self)

        guard let arr = create()?.takeRetainedValue() else { return false }
        list = arr
        for i in 0..<CFArrayGetCount(arr) {
            guard let p = CFArrayGetValueAtIndex(arr, i) else { continue }
            let dev = UnsafeMutableRawPointer(mutating: p)
            register(dev, mtCallback)
            startFn(dev, 0)
            devices.append(dev)
        }
        return !devices.isEmpty
    }

    func stop() {
        for d in devices {
            unregister?(d, mtCallback)
            stopFn?(d)
        }
        devices.removeAll()
        list = nil
    }
}

private let mtCallback: Multitouch.Callback = { _, touches, count, _, _ in
    let n = Int(count)
    if let touches = touches, n > 0 {
        GestureEngine.shared.process(UnsafeBufferPointer(start: touches, count: n))
    } else {
        GestureEngine.shared.process(UnsafeBufferPointer(start: nil, count: 0))
    }
    return 0
}
