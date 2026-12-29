import AppKit

/// A space of its own that stays put while the others slide past, or that lies above the lock screen.
/// macOS has no public way to do either, so it uses private SkyLight functions, looked up at run time.
/// If an update removes them, `init` fails and nothing else breaks.
final class FixedSpace {
    private typealias Connection = @convention(c) () -> Int32
    private typealias Create = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias SetLevel = @convention(c) (Int32, Int32, Int32) -> Int32
    private typealias Show = @convention(c) (Int32, CFArray) -> Int32
    private typealias AddWindows = @convention(c) (Int32, Int32, CFArray, Int32) -> Int32

    enum Level: Int32 {
        /// Among ordinary windows, so menus and dragged files still go above, and the lock screen (300) covers it.
        case desktop = 0
        /// Above the lock screen, where notifications appear.
        case aboveLockScreen = 400
    }

    private let connection: Int32
    private let space: Int32
    private let addWindows: AddWindows

    init?(_ level: Level) {
        guard let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY) else { return nil }
        func find<T>(_ name: String, _ type: T.Type) -> T? { dlsym(library, name).map { unsafeBitCast($0, to: type) } }
        guard let main = find("SLSMainConnectionID", Connection.self), let create = find("SLSSpaceCreate", Create.self),
              let setLevel = find("SLSSpaceSetAbsoluteLevel", SetLevel.self), let show = find("SLSShowSpaces", Show.self),
              let addWindows = find("SLSSpaceAddWindowsAndRemoveFromSpaces", AddWindows.self) else { return nil }
        connection = main()
        space = create(connection, 1, 0)
        guard space != 0 else { return nil }
        self.addWindows = addWindows
        _ = setLevel(connection, space, level.rawValue)
        _ = show(connection, [space] as CFArray)
    }

    func add(_ window: NSWindow) {
        _ = addWindows(connection, space, [window.windowNumber] as CFArray, 7)
    }
}
