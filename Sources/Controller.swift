import Cocoa

/// AX requests can block. Keep key release independent of the AX queue.
final class Ticket {
    private let lock = NSLock()
    private var cancelled = false
    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
    var valid: Bool { lock.lock(); defer { lock.unlock() }; return !cancelled }
}

final class Controller {
    private let queue = DispatchQueue(label:"DiveLonger.AX")
    private var ticket: Ticket?
    private var owner: Int?
    private var fnUp: CGEvent?
    private var watchdog: Timer?
    private var checking = false
    private var expires = 0.0
    private var quietUntil = 0.0
    var useFn = true
    var allowSubmission = true
    var notice: (String, Bool) -> Void = { _,_ in }
    var now: Double { ProcessInfo.processInfo.systemUptime }
    var working: Bool { ticket != nil }

    func clear(_ message: String? = nil) {
        ticket?.cancel()
        ticket = nil; owner = nil
        watchdog?.invalidate(); watchdog = nil
        if let up = fnUp {
            up.post(tap:.cghidEventTap)
            fnUp = nil
            quietUntil = now + 0.50
        }
        if let message { notice(message,false) }
    }
    func handle(_ action: Gesture, slot: Int, step: Bool) {
        if let owner, owner != slot { return }
        if action == .timeout {
            if owner == slot { clear(L("Shortcut timed out. Dictation stopped.")) }
            return
        }
        if ticket != nil {
            guard owner == slot else { return }
            let next = intent(action,step:step,speaking:true,hasDraft:false)
            if next == .finish || next == .cancel {
                clear(fnUp == nil ? L("Wait for “Speak now” before releasing.") : L("Review your draft, then tap to send."))
            }
            return
        }
        guard action != .release, now >= quietUntil else { return }
        let token = Ticket()
        ticket = token
        let start = action == .hold || (action == .tap && step)
        if start { owner = slot }
        let typeOnly = !useFn
        expires = now + 60
        watchdog = Timer.scheduledTimer(withTimeInterval:0.2,repeats:true) { [weak self] _ in
            guard let self, self.ticket === token else {return}
            if self.now >= self.expires { self.clear(L("Timed out. Nothing sent.")) }
        }
        if let watchdog { RunLoop.main.add(watchdog,forMode:.common) }
        queue.async {
            do {
                let sky = try Skydive()
                guard token.valid else { return }
                if action == .doubleTap {
                    try sky.hide()
                    self.complete(token,L("Window hidden"))
                    return
                }
                let current = sky.editor()
                let hasText = current?.draft.map { !$0.isEmpty } ?? false
                let next = intent(action,step:step,speaking:false,hasDraft:hasText)
                if next == .send, let current {
                    guard self.allowSubmission else { throw Problem(L("Sending is disabled in test mode.")) }
                    try sky.submit(current,valid:{token.valid})
                    self.complete(token,L("Return pressed. Check Skydive."))
                    return
                }
                // A tap with the composer closed is also a text-only entry point.
                let e = try sky.prepare(valid:{token.valid})
                if next != .start || typeOnly {
                    self.complete(token,L("Text box ready. Type or dictate now."))
                    return
                }
                guard e.same(sky.editor()), e.focused, e.draft == "" else { throw Problem(L("Focus changed. Dictation did not start.")) }
                DispatchQueue.main.async {
                    guard self.ticket === token else {return}
                    guard self.pressFn() else { self.clear(L("Cannot trigger Fn. Check permissions.")); return }
                    self.notice(step ? L("Speak now  ·  Tap to finish") : L("Speak now  ·  Release to finish"),true)
                    self.watch(sky,e,token)
                }
            } catch { self.complete(token,String(describing:error)) }
        }
    }
    private func complete(_ token: Ticket, _ message: String) {
        DispatchQueue.main.async {
            guard self.ticket === token else {return}
            self.clear(message)
        }
    }
    private func pressFn() -> Bool {
        guard AXIsProcessTrusted(), let source = CGEventSource(stateID:.hidSystemState),
              let down = CGEvent(keyboardEventSource:source,virtualKey:63,keyDown:true),
              let up = CGEvent(keyboardEventSource:source,virtualKey:63,keyDown:false) else { return false }
        down.type = .flagsChanged; up.type = .flagsChanged
        down.flags = .maskSecondaryFn; up.flags = []
        fnUp = up
        down.post(tap:.cghidEventTap)
        return true
    }
    private func watch(_ sky:Skydive, _ e:Editor, _ token:Ticket) {
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval:0.25,repeats:true) { [weak self] _ in
            guard let self, self.ticket === token else {return}
            if self.now >= self.expires { self.clear(L("Dictation stopped at the 60-second limit.")); return }
            if self.checking {return}
            self.checking = true
            self.queue.async {
                let valid = !sky.process.isTerminated && e.focused && e.same(sky.editor())
                DispatchQueue.main.async {
                    self.checking = false
                    if !valid && self.ticket === token { self.clear(L("Focus changed. Fn released.")) }
                }
            }
        }
        if let watchdog { RunLoop.main.add(watchdog,forMode:.common) }
    }
}
