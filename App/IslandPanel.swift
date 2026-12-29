import AppKit
import IslandCore
import SwiftUI

/// A borderless panel above the menu bar. It takes the keyboard only while a search field is in use, or when it was opened with a shortcut or the menu.
final class IslandPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    var onSwipe: ((SwipeTracker.Direction) -> Void)?
    private var swipe = SwipeTracker()

    /// Watches for sideways swipes before any view gets the event, because lists and cards keep it to themselves.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .scrollWheel { trackSwipe(event) }
        super.sendEvent(event)
    }

    /// Two fingers sideways on the trackpad. A mouse wheel has no phase, so it does nothing here.
    private func trackSwipe(_ event: NSEvent) {
        if event.phase == .began { swipe.begin() }
        if !event.phase.isEmpty, let direction = swipe.move(x: event.scrollingDeltaX, y: event.scrollingDeltaY) {
            onSwipe?(direction)
        }
        if event.phase == .ended || event.phase == .cancelled { swipe.end() }
    }

    enum Key { case escape, left, right }
    var onKey: ((Key) -> Void)?

    /// Gets only the keys that no view used.
    override func keyDown(with event: NSEvent) {
        switch event.specialKey {
        case .leftArrow: onKey?(.left)
        case .rightArrow: onKey?(.right)
        case .downArrow: moveFocus(like: event)
        case .upArrow: moveFocus(like: event, back: true)
        default: if event.keyCode == 53 { onKey?(.escape) } else { super.keyDown(with: event) }
        }
    }

    override func cancelOperation(_ sender: Any?) { onKey?(.escape) }

    /// Up and down do the same as Tab.
    private func moveFocus(like event: NSEvent, back: Bool = false) {
        guard let tab = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: back ? .shift : [], timestamp: event.timestamp,
                                         windowNumber: windowNumber, context: nil, characters: back ? "\u{19}" : "\t",
                                         charactersIgnoringModifiers: back ? "\u{19}" : "\t", isARepeat: false, keyCode: 48) else { return }
        sendEvent(tab)
    }

    private var acceptsTyping = false

    func setTyping(_ on: Bool) {
        guard on != acceptsTyping else { return }
        acceptsTyping = on
        if on {
            makeKey()
        } else if isKeyWindow {
            // Leaving the screen is what hands the keyboard back to the app in front.
            orderOut(nil)
            orderFrontRegardless()
        }
    }

    override var canBecomeKey: Bool { acceptsTyping }
    override var canBecomeMain: Bool { false }

    // AppKit would otherwise push the panel below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

/// Buttons work on the first click, although the panel is never the active window.
final class IslandHostingView: NSHostingView<IslandView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Reports the pointer entering and leaving, even though the app is never active.
final class HoverView: NSView {
    var onHover: ((Bool) -> Void)?
    var onClick: (() -> Void)?
    /// The empty room around the open island, where the pointer is already outside.
    var margin: CGFloat = 0 { didSet { if margin != oldValue { updateTrackingAreas() } } }
    /// Files from another app are over the island, or have left it.
    var onFileDrag: ((DropZone?) -> Void)?
    var onFileDrop: (([URL], DropZone) -> Void)?
    var acceptsFiles = false {
        didSet { if acceptsFiles { registerForDraggedTypes([.fileURL]) } else { unregisterDraggedTypes() } }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        // Files dragged out of the shelf pass over it on the way.
        guard sender.draggingSource == nil else { return [] }
        onFileDrag?(zone(for: sender))
        return operation(for: sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard sender.draggingSource == nil else { return [] }
        onFileDrag?(zone(for: sender))
        return operation(for: sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        if sender?.draggingSource == nil { onFileDrag?(nil) }
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let files = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                                          options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        onFileDrop?(files, zone(for: sender))
        return !files.isEmpty
    }

    /// The left half is the shelf, the right half AirDrop.
    private func zone(for sender: NSDraggingInfo) -> DropZone {
        convert(sender.draggingLocation, from: nil).x < bounds.midX ? .shelf : .airDrop
    }

    /// Never "move", so the other app leaves the original alone.
    private func operation(for sender: NSDraggingInfo) -> NSDragOperation {
        let offered = sender.draggingSourceOperationMask
        return [.generic, .copy, .link].first { offered.contains($0) } ?? []
    }

    // AppKit would wait for some other event before it follows the pointer in the new size.
    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        updateTrackingAreas()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        // The island touches the top edge, so there is no margin there.
        let island = CGRect(x: margin, y: margin, width: max(bounds.width - 2 * margin, 0), height: max(bounds.height - margin, 0))
        addTrackingArea(NSTrackingArea(rect: island, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onClick?() }
    override func mouseEntered(with event: NSEvent) { onHover?(true) }
    override func mouseExited(with event: NSEvent) { onHover?(false) }
}
