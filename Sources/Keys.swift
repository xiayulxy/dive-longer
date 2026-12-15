import Cocoa
import Carbon

struct Shortcut: Codable, Equatable {
    var code: UInt32
    var mods: UInt32
    var name: String
    static let standard = Shortcut(code:2, mods: UInt32(controlKey | optionKey), name:"D")
    static let remote = Shortcut(code:105,mods:0,name:"F13")
    static let functionKeys: [UInt32] = [122,120,99,118,96,97,98,100,101,109,103,111,105,107,113,106,64,79,80,90]
    var display: String {
        [(controlKey,"⌃"),(optionKey,"⌥"),(shiftKey,"⇧"),(cmdKey,"⌘")].map { mods & UInt32($0.0) > 0 ? $0.1 : "" }.joined() + name
    }
    init(code: UInt32, mods: UInt32, name:String) {self.code=code; self.mods=mods; self.name=name}
    init?(_ e:NSEvent) {
        let flags = e.modifierFlags
        var mask:UInt32 = 0
        for (flag,bit) in [(NSEvent.ModifierFlags.control,controlKey),(.option,optionKey),(.shift,shiftKey),(.command,cmdKey)] {
            if flags.contains(flag) { mask |= UInt32(bit) }
        }
        let code = UInt32(e.keyCode)
        if let i = Self.functionKeys.firstIndex(of:code) {
            self.init(code:code,mods:mask,name:"F\(i+1)")
        } else {
            guard mask & UInt32(cmdKey | controlKey | optionKey) != 0,
                  let s=e.characters(byApplyingModifiers:[])?.uppercased(),
                  s.count == 1, s.range(of:"^[A-Z0-9 ]$", options:.regularExpression) != nil else {return nil}
            self.init(code:code,mods:mask,name:s == " " ? "Space" : s)
        }
    }
}
struct Binding: Codable {
    var shortcut: Shortcut
    var active: Bool
    var step: Bool
    static let defaults = [Binding(shortcut:.standard,active:true,step:false),
                           Binding(shortcut:.remote,active:false,step:false)]
}
private let signature: OSType = 0x444C4E47
final class Keys {
    private var refs = [Int:EventHotKeyRef]()
    private var buttons = [Button(),Button()]
    private var handler: EventHandlerRef?
    private var timer: Timer?
    var receive: (Gesture,Int,Bool) -> Void = { _,_,_ in }
    var now: Double {ProcessInfo.processInfo.systemUptime}
    init() {
        var types = [kEventHotKeyPressed,kEventHotKeyReleased].map { EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32($0)) }
        let status = InstallEventHandler(GetApplicationEventTarget(), { _,event,context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,
                                    MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr,
                  id.signature == signature, id.id < 2 else {return OSStatus(eventNotHandledErr)}
            let keys = Unmanaged<Keys>.fromOpaque(context).takeUnretainedValue()
            keys.edge(Int(id.id),GetEventKind(event) == UInt32(kEventHotKeyPressed))
            return noErr
        },types.count,&types,Unmanaged.passUnretained(self).toOpaque(),&handler)
        if status != noErr { handler = nil }
    }
    private func edge(_ i:Int, _ down:Bool) {
        guard refs[i] != nil else {return}
        let t = now
        dispatch(buttons[i].edge(down:down,at:t),i)
        if timer == nil {
            let timer = Timer(timeInterval:0.018,repeats:true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(timer,forMode:.common)
            self.timer=timer
        }
    }
    private func tick() {
        let t = now
        for i in buttons.indices {
            dispatch(buttons[i].tick(t),i)
        }
        if !buttons.contains(where:{$0.pending}) {timer?.invalidate();timer=nil}
    }
    private func dispatch(_ events:[Gesture],_ i:Int) {
        for g in events {receive(g,i,buttons[i].step)}
    }
    func stop() {
        for r in refs.values { UnregisterEventHotKey(r) }
        refs.removeAll()
        timer?.invalidate(); timer=nil
        buttons=[Button(),Button()]
    }
    func register(_ bindings:[Binding]) -> [Int] {
        stop()
        var failed = [Int]()
        for (idx,b) in bindings.prefix(2).enumerated() where b.active {
            var ref: EventHotKeyRef?
            let hot = b.shortcut
            let id = EventHotKeyID(signature:signature,id:UInt32(idx))
            guard handler != nil, RegisterEventHotKey(hot.code,hot.mods,id,GetApplicationEventTarget(),0,&ref) == noErr,
                  let ref else {failed.append(idx); continue}
            refs[idx]=ref; buttons[idx].step=b.step
        }
        return failed
    }
    deinit {stop(); if let handler {RemoveEventHandler(handler)}}
}
