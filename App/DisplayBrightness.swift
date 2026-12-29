import CoreGraphics
import Darwin

/// The built-in display's brightness. macOS has no public way to change it, so this uses private DisplayServices
/// functions, looked up at run time. Without them the keys are left to macOS.
enum DisplayBrightness {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let functions: (get: Get, set: Set)? = {
        guard let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let get = dlsym(library, "DisplayServicesGetBrightness"), let set = dlsym(library, "DisplayServicesSetBrightness") else { return nil }
        return (unsafeBitCast(get, to: Get.self), unsafeBitCast(set, to: Set.self))
    }()

    /// Nil while the lid is closed.
    private static var display: CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        guard CGGetActiveDisplayList(16, &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }

    static var level: Double? {
        guard let functions, let display else { return nil }
        var level: Float = 0
        return functions.get(display, &level) == 0 ? Double(level) : nil
    }

    static func set(_ level: Double) -> Bool {
        guard let functions, let display else { return false }
        return functions.set(display, Float(level)) == 0
    }
}
