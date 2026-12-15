import Cocoa

private let accent = NSColor(srgbRed:0.13,green:0.32,blue:0.89,alpha:1)
private let ink = NSColor(srgbRed:0.09,green:0.135,blue:0.23,alpha:1)
private let muted = NSColor(srgbRed:0.33,green:0.39,blue:0.49,alpha:1)
private func color(_ hex:Int)->NSColor {
    NSColor(srgbRed:CGFloat(hex >> 16)/255,green:CGFloat(hex >> 8 & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1)
}
final class Settings: NSObject, NSWindowDelegate {
    let window = NSWindow(contentRect:NSRect(x:0,y:0,width:564,height:584),styleMask:[.titled,.closable],backing:.buffered,defer:false)
    private let body = NSView(frame:NSRect(x:0,y:0,width:564,height:584))
    private var active=[NSButton](), shortcuts=[NSButton](), modes=[NSPopUpButton]()
    private var fn = NSButton()
    private var test = NSButton()
    private var hint = NSTextField(), status = NSTextField()
    private var monitor: Any?
    private var slot:Int?
    private var recordingName = ""
    var changed: ((Int,Shortcut?,Bool,Bool)->Void)?
    var voice: ((Bool)->Void)?
    var testing: ((Bool)->Void)?
    var pause: ((Bool)->Void)?
    var refresh: (()->Void)?
    var isTesting: Bool {test.state == .on}
    override init() {
        super.init()
        window.isReleasedWhenClosed = false
        window.title = "Dive Longer"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named:.aqua)
        window.backgroundColor = color(0xf4f6fa)
        body.wantsLayer=true; body.layer?.backgroundColor=color(0xf4f6fa).cgColor
        window.contentView = body
        window.delegate = self
        window.center()
        box(24,15,54,54,accent,15)
        let image = NSImageView(frame:frame(32,23,38,38))
        image.image=NSImage(systemSymbolName:"waveform",accessibilityDescription:"Dive Longer")
        image.contentTintColor = .white
        image.imageScaling = .scaleProportionallyUpOrDown
        body.addSubview(image)
        _=label("Dive Longer",94,13,350,34,26,.bold,ink)
        _=label(L("Dictate on demand. Spend less time in listening mode."),95,48,406,22,13,.regular,muted)
        box(24,90,516,60,color(0xe6edff),12)
        status=label(L("Checking Accessibility and Skydive…"),40,109,345,24,14,.medium,accent)
        _=button(L("Permissions"),422,104,100,34,#selector(access))
        _=label(L("Shortcuts"),27,166,260,24,15,.semibold,ink)
        _=label(L("Click a shortcut to change it"),278,167,256,23,12,.regular,muted,.right)
        box(24,198,516,116,.white,14)
        box(42,255,480,1,color(0xe6e9f0),0)
        for (i,title) in [L("Keyboard shortcut"),L("Remote button")].enumerated() {
            let top=210+58*i
            let check=NSButton(checkboxWithTitle:title,target:self,action:#selector(toggle(_:)))
            check.tag=i;check.frame=frame(40,top,146,32);body.addSubview(check);active.append(check)
            let b=button(L("Record"),194,top,137,34,#selector(record(_:)))
            b.tag=i;shortcuts.append(b)
            let mode=NSPopUpButton(frame:frame(351,top+1,169,31),pullsDown:false)
            mode.addItems(withTitles:[L("Hold to talk"),L("Tap in steps")])
            mode.tag=i;mode.target=self;mode.action = #selector(toggle(_:))
            body.addSubview(mode);modes.append(mode)
        }
        fn=NSButton(checkboxWithTitle:L("Use Fn for dictation"),target:self,action:#selector(voiceChange))
        fn.frame=frame(28,328,430,28);body.addSubview(fn)
        _=label(L("Requires hold-Fn dictation. Turn this off to type or use your own dictation key."),30,357,506,24,12,.regular,muted)
        box(24,390,516,94,.white,14)
        _=label(L("Hold to talk, release to review, tap to send, double tap to hide."),40,403,482,22,14,.semibold,ink)
        _=label(L("In step mode, tap to start, tap to stop, then tap to send."),40,430,490,20,13,.regular,muted)
        _=label(L("With a draft or active task, the window stays open."),40,453,490,20,13,.regular,muted)
        test=NSButton(checkboxWithTitle:L("Test shortcuts without dictating or sending"),target:self,action:#selector(testChange))
        test.frame=frame(28,499,365,26);body.addSubview(test)
        hint=label(L("Settings save automatically. Map your remote button first."),30,534,410,38,12,.medium,muted)
        hint.maximumNumberOfLines=2;hint.lineBreakMode = .byWordWrapping
        let done=button(L("Done"),451,524,84,34,#selector(close))
        done.bezelColor=accent
    }
    private func frame(_ x:Int,_ y:Int,_ w:Int,_ h:Int)->NSRect {NSRect(x:x,y:584-y-h,width:w,height:h)}
    private func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ c:NSColor,_ radius:CGFloat){
        let v=NSView(frame:frame(x,y,w,h));v.wantsLayer=true;v.layer?.backgroundColor=c.cgColor;v.layer?.cornerRadius=radius;body.addSubview(v)
    }
    private func label(_ s:String,_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ size:CGFloat,_ weight:NSFont.Weight,_ c:NSColor,_ align:NSTextAlignment = .left)->NSTextField {
        let l=NSTextField(labelWithString:s);l.frame=frame(x,y,w,h);l.font = .systemFont(ofSize:size,weight:weight)
        l.textColor=c;l.alignment=align;body.addSubview(l);return l
    }
    private func button(_ text:String,_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ action:Selector)->NSButton {
        let b=NSButton(title:text,target:self,action:action);b.bezelStyle = .rounded;b.frame=frame(x,y,w,h)
        body.addSubview(b);return b
    }
    func sync(_ list:[Binding],_ useFn:Bool) {
        for (i,b) in list.enumerated() {
            active[i].state=b.active ? .on:.off
            shortcuts[i].title=b.shortcut.display
            modes[i].selectItem(at:b.step ? 1:0)
        }
        fn.state=useFn ? .on:.off
    }
    func feedback(_ text:String){ hint.stringValue=text }
    func updateStatus(_ text:String) {status.stringValue=text}
    @objc private func toggle(_ sender:NSControl) {
        let i=sender.tag
        cancelRecord()
        changed?(i,nil,active[i].state == .on,modes[i].indexOfSelectedItem == 1)
    }
    @objc private func record(_ sender:NSButton) {
        cancelRecord()
        slot=sender.tag; recordingName=sender.title; sender.title=L("Press keys… Esc")
        pause?(true)
        feedback(L("Press F1–F20 or combine a letter, number or Space with ⌘, ⌥ or ⌃."))
        monitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] e in
            guard let self,let i=self.slot else {return e}
            if e.keyCode == 53 {self.cancelRecord();return nil}
            guard !e.isARepeat,let key=Shortcut(e) else {NSSound.beep();return nil}
            self.cancelRecord()
            self.changed?(i,key,true,self.modes[i].indexOfSelectedItem==1)
            return nil
        }
    }
    private func cancelRecord(){
        guard let i=slot else {return}
        if let monitor {NSEvent.removeMonitor(monitor)}
        monitor=nil;slot=nil;shortcuts[i].title=recordingName
        feedback(L("Shortcut capture ended."))
        pause?(false)
    }
    func windowDidResignKey(_ notification: Notification){cancelRecord()}
    func windowWillClose(_ notification: Notification) {
        cancelRecord()
        if isTesting {test.state = .off; testChange()}
    }
    @objc private func voiceChange(){voice?(fn.state == .on)}
    @objc private func testChange(){testing?(isTesting)}
    @objc private func close(){window.performClose(nil)}
    @objc private func access(){
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _=AXIsProcessTrustedWithOptions([prompt:true] as CFDictionary)
        if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"){NSWorkspace.shared.open(url)}
    }
    func show() {refresh?(); NSApp.activate(ignoringOtherApps:true);window.makeKeyAndOrderFront(nil)}
    func preview(_ path:String) throws {
        body.layoutSubtreeIfNeeded()
        guard let rep=body.bitmapImageRepForCachingDisplay(in:body.bounds) else {throw Problem("Missing bitmap")}
        body.cacheDisplay(in:body.bounds,to:rep)
        guard let data=rep.representation(using:.png,properties:[:]) else {throw Problem("PNG unavailable")}
        try data.write(to:URL(fileURLWithPath:path))
    }
}
