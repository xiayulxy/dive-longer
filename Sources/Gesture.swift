import Foundation

/// One state machine per registered shortcut. Times use a monotonic clock.
enum Gesture: Equatable { case hold, release, tap, doubleTap, timeout }
struct Button {
    static let threshold = 0.38
    static let gap = 0.29
    var step = false
    private(set) var downAt: Double?
    private var tapAt: Double?
    private var held = false
    private var second = false
    private var waitingForRelease = false
    init(step: Bool = false) { self.step = step }
    var pending: Bool { downAt != nil || tapAt != nil }

    mutating func tick(_ now: Double) -> [Gesture] {
        if let down = downAt {
            if now - down >= 60 {
                // Stop the timer, but don't turn a repeat from this press into a new tap.
                self = Button(step: step)
                waitingForRelease = true
                return [.timeout]
            }
            if !step && !held && now - down >= Self.threshold {
                held = true
                return [.hold]
            }
        }
        if let tap = tapAt, now - tap >= Self.gap {
            tapAt = nil
            return [.tap]
        }
        return []
    }
    mutating func edge(down: Bool, at now: Double) -> [Gesture] {
        var actions = tick(now)
        if waitingForRelease {
            if !down { waitingForRelease = false }
            return actions
        }
        if down {
            guard downAt == nil else { return actions }
            second = tapAt != nil
            tapAt = nil
            downAt = now
        } else {
            guard downAt != nil else { return actions }
            downAt = nil
            if held { actions.append(.release) }
            else if second { actions.append(.doubleTap) }
            else { tapAt = now }
            held = false
            second = false
        }
        return actions
    }
}

enum Intent: Equatable { case start, finish, send, hide, cancel, nothing }
func intent(_ action: Gesture, step: Bool, speaking: Bool, hasDraft: Bool) -> Intent {
    switch action {
    case .timeout: return .cancel
    case .release: return speaking && !step ? .finish : .nothing
    case .hold: return speaking ? .nothing : .start
    case .doubleTap: return speaking ? .cancel : .hide
    case .tap:
        if speaking { return step ? .finish : .nothing }
        return step && !hasDraft ? .start : .send
    }
}

struct Session {
    let enabled: Set<String>
    let names: Set<String>
    var text: Bool { enabled.contains("Start Voice") && !names.contains("Stop Voice") }
    var busy: Bool { enabled.contains("Stop Skydive") || enabled.contains("Stop Skydive and Hide Composer") }
    var closed: Bool { text && !busy && enabled.contains("Show Composer") }
    var ready: Bool { text && !busy && enabled.contains("Hide Composer") && names.contains("Stop Skydive") }
    // Skydive can warm up while a draft is present.
    var acceptsDraft: Bool {
        ready || (text && enabled.isSuperset(of: ["Stop Skydive", "Stop Skydive and Hide Composer"]))
    }
}

enum Guard {
    static func canSend(_ initial: String, _ current: String?, focused: Bool, session: Session) -> Bool {
        session.acceptsDraft && focused && !initial.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && initial == current
    }
    static func canHide(_ draft: String?, session: Session) -> Bool {
        session.ready && draft?.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty == true
    }
}
