import CoreGraphics

/// Posts synthetic mouse clicks. Requires Accessibility permission.
enum MouseClicker {
    /// Current cursor location in global CoreGraphics coordinates (origin at top-left of the primary display).
    static func cursorLocation() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    static func isFnDown() -> Bool {
        CGEventSource.flagsState(.combinedSessionState).contains(.maskSecondaryFn)
    }

    static func click(_ button: MouseButtonChoice, kind: ClickKind, at point: CGPoint) {
        let (down, up, cgButton): (CGEventType, CGEventType, CGMouseButton) = {
            switch button {
            case .left: (.leftMouseDown, .leftMouseUp, .left)
            case .right: (.rightMouseDown, .rightMouseUp, .right)
            case .middle: (.otherMouseDown, .otherMouseUp, .center)
            }
        }()

        let count = kind == .double ? 2 : 1
        for clickState in 1...count {
            post(down, at: point, button: cgButton, clickState: clickState)
            post(up, at: point, button: cgButton, clickState: clickState)
        }
    }

    private static func post(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clickState: Int) {
        guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button) else { return }
        event.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
        event.post(tap: .cghidEventTap)
    }
}
