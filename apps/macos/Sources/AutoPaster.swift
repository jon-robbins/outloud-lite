import AppKit
import ApplicationServices
import OutloudKit

@MainActor
enum AutoPaster {
    enum Delivery: Equatable {
        case pasted
        case copied(Reason)
        enum Reason: Equatable { case autoPasteOff, noPermission, noTextField }
    }

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    /// The apps whose accessibility tree was asked for.
    private static var opened = Set<pid_t>()

    /// Asks an Electron or Chromium app to build its accessibility tree. Such an app does it only
    /// once an assistive tool asks with `AXManualAccessibility`; before that its text fields are
    /// invisible to `deliver`, which then only copies (VS Code, Claude). The tree takes a moment,
    /// so this is called when a recording starts, not when it ends. Any other app answers with an
    /// error, which is ignored.
    static func openAccessibilityTree(of pid: pid_t) {
        guard isTrusted, opened.insert(pid).inserted else { return }
        Task.detached {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.1)
            _ = AXUIElementSetAttributeValue(
                app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        }
    }

    static func deliver(_ text: String, autoPaste: Bool) -> Delivery {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        guard autoPaste else { return .copied(.autoPasteOff) }
        guard isTrusted else { return .copied(.noPermission) }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.1)
        guard let element = ContextReader.element(kAXFocusedUIElementAttribute, of: system),
            ContextReader.acceptsText(element)
        else { return .copied(.noTextField) }
        guard let current = ContextReader.element(kAXFocusedUIElementAttribute, of: system),
            CFEqual(current, element)
        else { return .copied(.noTextField) }
        let source = CGEventSource(stateID: .combinedSessionState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        else { return .copied(.noTextField) }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return .pasted
    }
}

/// One bounded read, invoked off the main actor while microphone capture starts independently.
enum ContextReader {
    static func capture(pid: pid_t, appName: String) -> CleanupContext {
        guard AXIsProcessTrusted() else { return .empty }
        let application = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(application, 0.1)
        let system = AXUIElementCreateSystemWide()
        guard let focused = element(kAXFocusedUIElementAttribute, of: system), acceptsText(focused)
        else { return .empty }
        var focusedPID: pid_t = 0
        guard AXUIElementGetPid(focused, &focusedPID) == .success, focusedPID == pid else {
            return .empty
        }
        let window = element(kAXFocusedWindowAttribute, of: application)
        let title = window.flatMap { string(kAXTitleAttribute, of: $0) } ?? ""
        var selected: CFTypeRef?
        var total: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(
                focused, kAXSelectedTextRangeAttribute as CFString, &selected) == .success,
            let selected, CFGetTypeID(selected) == AXValueGetTypeID(),
            AXUIElementCopyAttributeValue(
                focused, kAXNumberOfCharactersAttribute as CFString, &total) == .success,
            let count = (total as? NSNumber)?.intValue
        else { return CleanupContext(app: appName, window: title, text: "") }
        var selection = CFRange()
        guard AXValueGetValue(selected as! AXValue, .cfRange, &selection),
            let range = CleanupContext.textRange(
                selectionLocation: selection.location, selectionLength: selection.length,
                characterCount: count)
        else { return CleanupContext(app: appName, window: title, text: "") }
        var requested = CFRange(location: range.lowerBound, length: range.count)
        var text: CFTypeRef?
        if let parameter = AXValueCreate(.cfRange, &requested),
            AXUIElementCopyParameterizedAttributeValue(
                focused, kAXStringForRangeParameterizedAttribute as CFString, parameter, &text)
                == .success
        {
            return CleanupContext(app: appName, window: title, text: text as? String ?? "")
        }
        return CleanupContext(app: appName, window: title, text: "")
    }

    static func element(_ name: String, of parent: AXUIElement) -> AXUIElement? {
        AXUIElementSetMessagingTimeout(parent, 0.1)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, name as CFString, &value) == .success,
            let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        let element = value as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.1)
        return element
    }

    static func string(_ name: String, of element: AXUIElement) -> String? {
        AXUIElementSetMessagingTimeout(element, 0.1)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    static func acceptsText(_ element: AXUIElement) -> Bool {
        AXUIElementSetMessagingTimeout(element, 0.1)
        if string(kAXSubroleAttribute, of: element) == kAXSecureTextFieldSubrole as String {
            return false
        }
        let roles = [
            kAXTextFieldRole as String, kAXTextAreaRole as String, kAXComboBoxRole as String,
            "AXSearchField",
        ]
        if let role = string(kAXRoleAttribute, of: element), roles.contains(role) { return true }
        var settable: DarwinBoolean = false
        if AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &settable)
            == .success, settable.boolValue
        {
            return true
        }
        var range: CFTypeRef?
        return AXUIElementCopyAttributeValue(
            element, kAXSelectedTextRangeAttribute as CFString, &range) == .success
    }
}
