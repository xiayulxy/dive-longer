import Cocoa
import Carbon

// Test-only: inject events into this process' Carbon handler, never global key events.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let keys = Keys()
let control = Controller()
control.useFn = false
control.allowSubmission = false
let live = CommandLine.arguments.contains("--live")
var received = [Gesture]()
var routingFailure = false
var route = false
var notices = [String]()
control.notice = { message,_ in notices.append(message) }
keys.receive = { g,i,step in
    received.append(g)
    if route {
        if g == .tap && !step { routingFailure=true; return }
        control.handle(g,slot:i,step:step)
    }
}
func require(_ condition:Bool,_ text:String) throws {
    if !condition { throw Problem(text) }
}
func pump(_ seconds:Double) {
    RunLoop.main.run(until:Date().addingTimeInterval(seconds))
}
func send(_ slot:Int,_ down:Bool) throws {
    var event:EventRef?
    let kind = UInt32(down ? kEventHotKeyPressed:kEventHotKeyReleased)
    let result = CreateEvent(nil,OSType(kEventClassKeyboard),kind,GetCurrentEventTime(),0,&event)
    guard result == noErr, let event else {throw Problem("CreateEvent")}
    var id = EventHotKeyID(signature:0x444C4E47,id:UInt32(slot))
    try require(SetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),
                                  MemoryLayout<EventHotKeyID>.size,&id) == noErr,"parameter")
    try require(SendEventToEventTarget(event,GetApplicationEventTarget()) == noErr,"event target")
}
func tap(_ i:Int) throws {try send(i,true);pump(0.04);try send(i,false)}
func double(_ i:Int) throws {try tap(i);pump(0.06);try tap(i);pump(0.42)}
func wait(_ test:()->Bool) throws {
    for _ in 0..<50 {if test(){return};pump(0.08)}
    throw Problem("Timed out")
}
func run() throws {
    var list=Binding.defaults
    list[0].shortcut=Shortcut(code:79,mods:UInt32(controlKey|shiftKey),name:"F18")
    list[1]=Binding(shortcut:Shortcut(code:80,mods:UInt32(controlKey|shiftKey),name:"F19"),active:true,step:true)
    try require(keys.register(list).isEmpty,"shortcut registration")
    defer { keys.stop();control.clear() }
    try tap(0);pump(0.4)
    try double(0)
    try send(0,true);pump(0.44);try send(0,false)
    try tap(1);pump(0.4)
    try require(received == [.tap,.doubleTap,.hold,.release,.tap],"gesture integration: \(received)")
    print("PASS Carbon routing, both slots, hold/release, tap, double tap")
    guard live else {return}
    let sky=try Skydive()
    let original=NSWorkspace.shared.frontmostApplication?.processIdentifier
    let start=try sky.menu().0
    try require(start.closed && sky.editor()==nil,"Skydive not idle")
    route=true
    // No single tap is emitted while a draft is present. Submission is disabled.
    for (round,slot) in [0,1,0].enumerated() {
        if slot==0 {try send(0,true)} else {try tap(1)}
        try wait {sky.editor()?.focused == true && !control.working}
        if slot==0 {try send(0,false)}
        guard let e=sky.editor(),e.draft == "",e.focused else {throw Problem("Expected empty editor")}
        try require(original==NSWorkspace.shared.frontmostApplication?.processIdentifier,"Front app changed")
        if round==2 {
            let marker="Dive Longer · draft check"
            try require(AXUIElementSetAttributeValue(e.field,kAXValueAttribute as CFString,marker as CFString) == .success,"test draft")
            pump(0.3)
            try double(0)
            try wait {!control.working}
            guard e.same(sky.editor()),e.draft==marker,e.focused else {throw Problem("Draft changed, leaving it untouched")}
            try require(AXUIElementSetAttributeValue(e.field,kAXValueAttribute as CFString,"" as CFString) == .success,"clear marker")
            print("PASS double tap retained the draft")
            // Native warm-up can briefly expose Hide before it reports busy.
            // Wait for stable idle. Never stop a task or repeatedly press Hide.
            var consecutive = 0
            var attempted = false
            for _ in 0..<350 {
                pump(0.2)
                let s=try sky.menu().0
                if s.closed { break }
                guard original==NSWorkspace.shared.frontmostApplication?.processIdentifier else {
                    throw Problem("Active application changed")
                }
                if attempted { continue }
                guard e.same(sky.editor()), e.draft=="" else {
                    throw Problem("Editor changed. No further actions.")
                }
                consecutive = s.ready ? consecutive+1 : 0
                if consecutive >= 10 {
                    attempted=true
                    try double(0)
                    try wait { !control.working }
                }
            }
            let final=try sky.menu().0
            try require(final.closed,"Skydive did not return to idle after draft warm-up")
            print("PASS empty composer returned to idle")
            break
        }
        try wait { (try? sky.menu().0.ready)==true && e.draft=="" }
        try double(0)
        try wait { (try? sky.menu().0.closed)==true && !control.working }
        try require(!routingFailure && original==NSWorkspace.shared.frontmostApplication?.processIdentifier,"Unexpected input or foreground change")
        print("PASS text-only open, focus and hide for slot",slot)
    }
}
do {try run()} catch {print("FAIL",error);exit(1)}
