import Cocoa

final class App: NSObject, NSApplicationDelegate {
    private var item:NSStatusItem!
    private let settings=Settings()
    private let keys=Keys()
    private let controller=Controller()
    private var bindings=Binding.defaults
    private let defaults=UserDefaults.standard
    private var paused=false
    private var conflict=false
    private var toast:NSPanel?
    private var stamp=0
    private var timer:Timer?
    private let sleepCenter=NSWorkspace.shared.notificationCenter
    func applicationDidFinishLaunching(_ notification:Notification) {
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.image=NSImage(systemSymbolName:"waveform.circle",accessibilityDescription:"Dive Longer")
        let menu=NSMenu()
        menu.addItem(withTitle:L("Dive Longer Settings…"),action:#selector(open),keyEquivalent:",").target=self
        menu.addItem(withTitle:L("Pause Shortcuts"),action:#selector(toggle(_:)),keyEquivalent:"").target=self
        menu.addItem(.separator())
        menu.addItem(withTitle:L("Quit Dive Longer"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.menu=menu
        if let data=defaults.data(forKey:"bindings"),let list=try? JSONDecoder().decode([Binding].self,from:data),list.count==2 {bindings=list}
        controller.useFn=defaults.object(forKey:"fn") as? Bool ?? true
        settings.sync(bindings,controller.useFn)
        settings.refresh={ [weak self] in self?.status() }
        settings.voice={ [weak self] flag in
            self?.controller.clear(); self?.controller.useFn=flag; self?.defaults.set(flag,forKey:"fn")
        }
        settings.pause={ [weak self] flag in
            guard let self else {return}
            if flag {self.controller.clear();self.keys.stop()} else {self.register()}
        }
        settings.changed={ [weak self] i,key,enabled,step in
            guard let self else {return}
            let old=self.bindings
            if let key {self.bindings[i].shortcut=key}
            self.bindings[i].active=enabled; self.bindings[i].step=step
            let a=self.bindings[0],b=self.bindings[1]
            if a.active && b.active && a.shortcut.code == b.shortcut.code && a.shortcut.mods == b.shortcut.mods {
                self.bindings=old;self.settings.feedback(L("Choose a different shortcut for each input."))
            } else {
                self.register()
                if self.conflict {
                    self.bindings=old;self.register()
                    self.settings.feedback(L("Shortcut unavailable. Check System Settings or choose another."))
                } else {
                    self.defaults.set(try? JSONEncoder().encode(self.bindings),forKey:"bindings")
                    self.settings.feedback(L("Saved. Select “Test shortcuts” to check the binding."))
                }
            }
            self.settings.sync(self.bindings,self.controller.useFn)
        }
        settings.testing={ [weak self] test in
            self?.register()
            self?.settings.feedback(test ? L("Waiting for input… Close this window to exit test mode."):L("Test mode off. Shortcuts are active again."))
        }
        controller.notice={ [weak self] message,stay in self?.show(message,stay) }
        keys.receive={ [weak self] action,slot,step in
            guard let self else {return}
            if self.settings.isTesting {
                let name:[Gesture:String]=[.hold:L("Hold"),.tap:L("Tap"),.doubleTap:L("Double tap"),.release:L("Release"),.timeout:L("Timeout")]
                self.settings.feedback("\(slot==0 ? L("Keyboard"):L("Remote"))  ·  \(name[action]!)  ·  \(L("Test only. Skydive unchanged."))")
            } else {self.controller.handle(action,slot:slot,step:step)}
        }
        for name in [NSWorkspace.willSleepNotification,NSWorkspace.sessionDidResignActiveNotification] {
            sleepCenter.addObserver(self,selector:#selector(sleepNow),name:name,object:nil)
        }
        for name in [NSWorkspace.didWakeNotification,NSWorkspace.sessionDidBecomeActiveNotification] {
            sleepCenter.addObserver(self,selector:#selector(wake),name:name,object:nil)
        }
        register()
        timer=Timer.scheduledTimer(withTimeInterval:1,repeats:true){[weak self] _ in
            guard let self,self.settings.window.isVisible else {return}
            self.status()
        }
        if !defaults.bool(forKey:"introduced") || conflict {
            settings.show()
            defaults.set(true,forKey:"introduced")
        }
    }
    func status(){
        let state:String
        if paused {state=L("Shortcuts paused")}
        else if conflict {state=L("Shortcut in use. Choose another.")}
        else if !AXIsProcessTrusted() {state=L("Allow Accessibility. You can still test keys.")}
        else if NSRunningApplication.runningApplications(withBundleIdentifier:bundle).isEmpty {state=L("Open Skydive from ChatGPT first.")}
        else {state=L("Accessibility enabled  ·  Skydive running")}
        settings.updateStatus(state)
        item.button?.toolTip="Dive Longer  ·  "+state
    }
    @objc func open(){settings.show()}
    @objc func toggle(_ sender:NSMenuItem){
        paused.toggle();sender.state=paused ? .on:.off;register()
    }
    @objc func sleepNow(){controller.clear();keys.stop();toast?.orderOut(nil)}
    @objc func wake(){register()}
    func register(){
        controller.clear();toast?.orderOut(nil)
        conflict = !keys.register(paused ? []:bindings).isEmpty
        status()
    }
    func applicationWillTerminate(_ notification:Notification){sleepNow()}
    func show(_ text:String,_ stay:Bool){
        stamp+=1;let id=stamp
        let p=toast ?? NSPanel(contentRect:NSRect(x:0,y:0,width:388,height:48),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        toast=p;p.isOpaque=false;p.backgroundColor = .clear;p.level = .floating;p.ignoresMouseEvents=true;p.hidesOnDeactivate=false
        p.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.transient,.ignoresCycle]
        let box=NSView(frame:NSRect(x:0,y:0,width:388,height:48))
        box.wantsLayer=true;box.layer?.cornerRadius=18
        box.layer?.backgroundColor=NSColor(srgbRed:0.07,green:0.12,blue:0.23,alpha:0.95).cgColor
        let label=NSTextField(labelWithString:text)
        label.frame=NSRect(x:8,y:12,width:372,height:22);label.alignment = .center
        label.font = .systemFont(ofSize:14,weight:.medium);label.textColor = .white
        box.addSubview(label);p.contentView=box
        if let screen=NSScreen.main?.visibleFrame {p.setFrameOrigin(NSPoint(x:screen.midX-194,y:screen.minY+60))}
        p.orderFrontRegardless()
        if !stay {DispatchQueue.main.asyncAfter(deadline:.now()+2.3){[weak self] in if self?.stamp==id {p.orderOut(nil)}}}
    }
}
let args=CommandLine.arguments
let application=NSApplication.shared
application.setActivationPolicy(.accessory)
if args.contains("--doctor") {
    print("Accessibility:",AXIsProcessTrusted(),"Skydive running:",!NSRunningApplication.runningApplications(withBundleIdentifier:bundle).isEmpty)
    do {
        let sky=try Skydive()
        let state=try sky.menu().0
        print("Text mode:",state.text,"Idle:",state.closed,"Ready:",state.ready,"Busy:",state.busy)
    } catch {print(error);exit(1)}
    exit(0)
}
if args.count >= 3 && args[1]=="--preview" {
    let view=Settings()
    view.sync(Binding.defaults,true)
    view.updateStatus(L("Allow Accessibility. You can still test keys."))
    try view.preview(args[2])
    exit(0)
}
if args.contains("--check-bindings") {
    let keys=Keys()
    var bindings=Binding.defaults
    bindings[1].active=true
    let failed=keys.register(bindings)
    keys.stop()
    print("Shortcut registration failures:",failed)
    exit(failed.isEmpty ? 0:1)
}
if let id=Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier:id).count>1 {
    exit(0)
}
let delegate=App()
application.delegate=delegate
application.run()
