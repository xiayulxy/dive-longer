import Cocoa
import ApplicationServices

let bundle = "com.openai.sky.dive"
func read(_ el: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, key as CFString, &value) == .success else { return nil }
    return value
}
func children(_ e: AXUIElement) -> [AXUIElement] { read(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
func label(_ e: AXUIElement, _ s: String) -> Bool {
    (read(e, kAXTitleAttribute) as? String) == s || (read(e, kAXDescriptionAttribute) as? String) == s
}
struct Problem: Error, CustomStringConvertible {
    let description: String
    init(_ reason: String) { description = reason }
}
struct Editor {
    let window: AXUIElement
    let field: AXUIElement
    var focused: Bool { read(field, kAXFocusedAttribute) as? Bool == true }
    var draft: String? { (read(field, kAXValueAttribute) as? String)?.trimmingCharacters(in:.whitespacesAndNewlines) }
    func same(_ other: Editor?) -> Bool {
        guard let other else { return false }
        return CFEqual(window, other.window) && CFEqual(field, other.field)
    }
}
final class Skydive {
    let process: NSRunningApplication
    let app: AXUIElement
    init() throws {
        guard AXIsProcessTrusted() else { throw Problem(L("Allow Accessibility access for Dive Longer.")) }
        guard let p = NSRunningApplication.runningApplications(withBundleIdentifier: bundle)
            .first(where: { $0.isFinishedLaunching && !$0.isTerminated }) else {
            throw Problem(L("Launch Skydive from ChatGPT."))
        }
        process = p
        app = AXUIElementCreateApplication(p.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 0.25)
    }
    func menu() throws -> (Session, [String: AXUIElement]) {
        guard !process.isTerminated, let bar = read(app, kAXMenuBarAttribute),
              CFGetTypeID(bar) == AXUIElementGetTypeID(),
              let group = children(bar as! AXUIElement).first(where: { label($0,"Session") }),
              let menu = children(group).first else { throw Problem(L("Cannot find the Skydive Session menu.")) }
        var enabled = [String: AXUIElement]()
        var all = Set<String>()
        for item in children(menu) {
            guard let title = read(item,kAXTitleAttribute) as? String else { continue }
            all.insert(title)
            if read(item,kAXEnabledAttribute) as? Bool == true { enabled[title] = item }
        }
        return (Session(enabled: Set(enabled.keys), names: all), enabled)
    }
    func press(_ name: String, _ items: [String: AXUIElement]) throws {
        guard let item = items[name], AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
        else { throw Problem(L("Skydive is unavailable. Try again later.")) }
    }
    func editor() -> Editor? {
        guard let windows = read(app,kAXWindowsAttribute) as? [AXUIElement],
              let window = windows.first(where:{label($0,"Skydive Launcher")}) else { return nil }
        var list = [window], i = 0, voiceOff = false
        var field: AXUIElement?
        while i < list.count {
            let e = list[i]; i += 1
            if label(e,"Speak to Skydive") { voiceOff = true }
            if read(e,kAXRoleAttribute) as? String == "AXTextArea", label(e,"Instructions") { field = e }
            if voiceOff, let field { return Editor(window: window, field: field) }
            if list.count < 180 { list += children(e).prefix(180 - list.count) }
        }
        return nil
    }
    func prepare(valid: () -> Bool) throws -> Editor {
        let (s,items) = try menu()
        guard s.text else { throw Problem(L("Switch Skydive to text mode first.")) }
        guard !s.busy else { throw Problem(L("Wait for the task or review the draft first.")) }
        if s.closed && valid() { try press("Show Composer",items) }
        for _ in 0..<30 {
            guard valid() else { break }
            if let e = editor(), try menu().0.ready {
                guard e.draft == "" else { throw Problem(L("Review or clear the existing draft first.")) }
                if !e.focused && valid() {
                    AXUIElementSetAttributeValue(e.field,kAXFocusedAttribute as CFString,kCFBooleanTrue)
                }
                if valid() && e.focused && e.draft == "" { return e }
            }
            Thread.sleep(forTimeInterval: 0.075)
        }
        throw Problem(L("Hold until the text box is ready."))
    }
    func submit(_ e: Editor, valid: () -> Bool) throws {
        guard e.focused, let text = e.draft, !text.isEmpty else { throw Problem(L("Check the Skydive text box and draft.")) }
        Thread.sleep(forTimeInterval: 0.16)
        let state = try menu().0
        guard e.same(editor()), Guard.canSend(text,e.draft,focused:e.focused,session:state),
              let down = CGEvent(keyboardEventSource:nil,virtualKey:36,keyDown:true),
              let up = CGEvent(keyboardEventSource:nil,virtualKey:36,keyDown:false),
              !process.isTerminated, valid() else { throw Problem(L("Draft or focus changed. Nothing sent.")) }
        down.flags = []; up.flags = []
        down.postToPid(process.processIdentifier)
        up.postToPid(process.processIdentifier)
        // Never retry Return if delivery is uncertain.
    }
    func hide() throws {
        let (state,items) = try menu()
        if state.closed { return }
        guard let e = editor(), Guard.canHide(e.draft,session:state) else {
            throw Problem(L("Draft or task in progress. Window kept open."))
        }
        guard e.same(editor()), e.draft == "" else { throw Problem(L("Text box changed. Window kept open.")) }
        try press("Hide Composer",items)
        for _ in 0..<20 {
            Thread.sleep(forTimeInterval:0.1)
            if try menu().0.closed { return }
        }
        throw Problem(L("Still open? Double tap again when idle."))
    }
}
