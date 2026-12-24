import Cocoa
import ServiceManagement
import ApplicationServices
typealias App = NSRunningApplication
typealias AX = AXUIElement
let prefs = UserDefaults.standard
let login = SMAppService.mainApp
func read<T>(_ e:AX,_ key:String)->T? {
    var v:CFTypeRef?
    guard AXUIElementCopyAttributeValue(e,key as CFString,&v) == .success else {return nil}
    return v as? T
}
func windows(_ app:App)->[AX] {
    let ax = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(ax,0.15)
    let all:[AX] = read(ax,"AXWindows") ?? []
    return all.filter {read($0,"AXMinimized") == false && read($0,"AXFullScreen") != true && read($0,"AXRole") == "AXWindow"}
}
func setMini(_ e:AX,_ value:Bool)->Bool {
    AXUIElementSetAttributeValue(e,"AXMinimized" as CFString,value ? kCFBooleanTrue : kCFBooleanFalse) == .success
}
func target(_ p:CGPoint)->App? {
    var element:AX?
    let sys = AXUIElementCreateSystemWide()
    AXUIElementSetMessagingTimeout(sys,0.08)
    guard AXUIElementCopyElementAtPosition(sys,Float(p.x),Float(p.y),&element) == .success,
          let el=element, read(el,"AXSubrole") == "AXApplicationDockItem" else {return nil}
    var pid:pid_t=0
    AXUIElementGetPid(el,&pid)
    guard App(processIdentifier:pid)?.bundleIdentifier == "com.apple.dock" else {return nil}
    let apps=NSWorkspace.shared.runningApplications.filter{$0.activationPolicy == .regular}
    if let url:URL=read(el,"AXURL") {
        if let a=apps.first(where:{$0.bundleURL?.standardizedFileURL.path == url.standardizedFileURL.path}) {return a}
        if let id=Bundle(url:url)?.bundleIdentifier {return apps.first{$0.bundleIdentifier==id}}
    }
    guard let name:String=read(el,"AXTitle") else {return nil}
    let matches=apps.filter{$0.localizedName==name}
    return matches.count==1 ? matches.first : nil
}
func click(_ delta:CGFloat,_ seconds:Double)->Bool {delta<6 && seconds<0.48}
func action(_ same:Bool,_ saved:Bool,_ visible:Bool)->Int {
    if saved && (!same || !visible) {return 1}
    return same && visible ? -1 : 0
}
if CommandLine.arguments.contains("--test") {
    precondition(click(1,0.1) && !click(7,0.2) && !click(0,0.6))
    precondition(action(false,false,true)==0 && action(true,false,true) == -1)
    precondition(action(false,true,false)==1 && action(true,true,false)==1 && action(true,false,false)==0)
    print("OK");exit(0)
}
class Controller:NSObject, NSApplicationDelegate, NSMenuDelegate {
    var icon:NSStatusItem!
    var tap:CFMachPort?
    var down:(CGPoint,UInt64,App?,[AX])?
    var saved=[pid_t:(App,[AX])]()
    var excluded=prefs.dictionary(forKey:"excluded") as? [String:String] ?? [:]
    var paused=false
    var panel:Settings?
    var listening:Bool {tap.map { CGEvent.tapIsEnabled(tap:$0) } ?? false}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        settings()
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {false}
    @objc func settings(){
        if panel == nil {panel=Settings(owner:self)}
        check()
        panel?.populate(self)
        panel?.refresh(self)
        NSApp.activate(ignoringOtherApps:true)
        panel?.deminiaturize(nil)
        panel?.makeKeyAndOrderFront(nil)
    }
    @objc func showIcon(_ sender:NSButton){
        prefs.set(sender.state == .on,forKey:"showIcon")
        icon.isVisible=sender.state == .on
    }
    @objc func selectMode(_ sender:NSSegmentedControl){
        prefs.set(sender.selectedSegment==1,forKey:"hide")
    }
    func applicationDidFinishLaunching(_ note:Notification) {
        icon=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        icon.isVisible=prefs.bool(forKey:"showIcon")
        let glyph = NSImage(named:"StatusIcon")
        glyph?.size = NSSize(width:18,height:18)
        icon.button?.image = glyph ?? NSApp.applicationIconImage
        icon.button?.setAccessibilityLabel("点点收")
        let m=NSMenu();m.delegate=self;icon.menu=m
        if !prefs.bool(forKey:"configured") {
            do {try login.register();prefs.set(true,forKey:"configured")} catch {print(error)}
        }
        check()
        Timer.scheduledTimer(withTimeInterval:2,repeats:true){[weak self] _ in self?.check()}
        let event=NSAppleEventManager.shared().currentAppleEvent
        let automatic=event?.paramDescriptor(forKeyword:AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
            || event?.paramDescriptor(forKeyword:AEKeyword(keyAELaunchedAsLogInItem)) != nil
        if !automatic && !CommandLine.arguments.contains("--background") {
            settings()
        }
    }
    func check(){
        defer {
            if panel?.isVisible == true {panel?.refresh(self)}
            icon.button?.toolTip="点点收 · "+status
        }
        if let t=tap, !CFMachPortIsValid(t) {tap=nil}
        saved=saved.filter{!$0.value.0.isTerminated}
        if !AXIsProcessTrusted() {
            if let t=tap {CFMachPortInvalidate(t);tap=nil}
            return
        }
        if tap==nil {
            tap=CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,options:.defaultTap,eventsOfInterest:(1<<1)|(1<<2)|(1<<6),callback:{_,type,event,_ in
                controller.handle(type,event)
                return Unmanaged.passUnretained(event)
            },userInfo:nil)
            if let t=tap {CFRunLoopAddSource(CFRunLoopGetMain(),CFMachPortCreateRunLoopSource(nil,t,0),.commonModes)}
        }
        if let t=tap,!CGEvent.tapIsEnabled(tap:t){CGEvent.tapEnable(tap:t,enable:true)}
    }
    var status:String {!AXIsProcessTrusted() ? "请开启辅助功能" : paused ? "已暂停" : listening ? "运行中" : "监听未启动"}
    func handle(_ type:CGEventType,_ e:CGEvent){
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {down=nil;return}
        guard !paused,e.flags.intersection([.maskCommand,.maskControl,.maskAlternate,.maskShift]).isEmpty else {down=nil;return}
        let p=e.location
        if type == .leftMouseDown {
            let front=NSWorkspace.shared.frontmostApplication
            down=(p,e.timestamp,front,[])
            let stamp=e.timestamp
            DispatchQueue.main.async { [self] in
                guard down?.1==stamp,let a=target(p),a==front,!a.isHidden,excluded[a.bundleIdentifier ?? ""]==nil else{return}
                down?.3=windows(a)
            }
            return
        }
        guard let (start,time,front,visible)=down else{return}
        guard e.timestamp>=time,click(hypot(start.x-p.x,start.y-p.y),Double(e.timestamp-time)/1e9) else {down=nil;return}
        guard type == .leftMouseUp else{return}
        down=nil
        guard let app=target(p),let id=app.bundleIdentifier,excluded[id]==nil else{return}
        let pid=app.processIdentifier
        let previous=saved[pid]?.1 ?? []
        let candidates = visible.isEmpty && app==front && previous.isEmpty ? windows(app) : visible
        let mode=action(app==front,!previous.isEmpty,!candidates.isEmpty)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.09){[self] in
            guard !paused,!app.isTerminated else{return}
            if mode==1 {
                for w in previous where read(w,"AXMinimized")==true {_=setMini(w,false)}
                saved[pid]=nil
                app.activate(options:[])
            } else if mode == -1 && app.isActive {
                if prefs.bool(forKey:"hide"){app.hide();return}
                let changed=candidates.filter{setMini($0,true)}
                if changed.isEmpty {app.hide()}
                else {saved[pid]=(app,previous.filter{read($0,"AXMinimized")==true}+changed)}
            }
        }
    }
    func menuNeedsUpdate(_ menu:NSMenu){
        menu.removeAllItems()
        func add(_ title:String,_ selector:Selector?=nil)->NSMenuItem {
            let i=menu.addItem(withTitle:title,action:selector,keyEquivalent:"");i.target=self;return i
        }
        _=add("点点收  ·  "+status)
        _=add("设置…",#selector(settings))
        if !listening {_=add("打开辅助功能设置…",#selector(permission))}
        _=add(paused ? "继续使用":"暂停",#selector(pause))
        let hide=prefs.bool(forKey:"hide")
        add("最小化窗口",#selector(style(_:))).state=hide ? .off:.on
        let h=add("隐藏整个应用",#selector(style(_:)));h.tag=1;h.state=hide ? .on:.off
        add("登录时启动",#selector(startup)).state=login.status == .enabled ? .on:.off
        let sub=NSMenu();add("排除应用").submenu=sub
        fillExclusions(sub)
        menu.addItem(.separator());_=add("退出点点收",#selector(quit))
    }
    func fillExclusions(_ sub:NSMenu){
        var names=excluded
        for a in NSWorkspace.shared.runningApplications where a.activationPolicy == .regular {
            if let id=a.bundleIdentifier {names[id]=a.localizedName ?? id}
        }
        for (id,name) in names.sorted(by:{$0.value<$1.value}) {
            let item=sub.addItem(withTitle:name,action:#selector(toggle(_:)),keyEquivalent:"")
            item.target=self;item.representedObject=id;item.state=excluded[id]==nil ? .off:.on
        }
    }
    @objc func permission(){
        if !AXIsProcessTrusted() {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
        }
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)}
    @objc func pause(){paused.toggle();down=nil;check()}
    @objc func style(_ i:NSMenuItem){prefs.set(i.tag==1,forKey:"hide");check()}
    @objc func toggle(_ i:NSMenuItem){let id=i.representedObject as! String;excluded[id]=excluded[id]==nil ? i.title:nil;prefs.set(excluded,forKey:"excluded");DispatchQueue.main.async {self.panel?.populate(self)}}
    @objc func startup(){
        defer {check()}
        do {
            if login.status == .requiresApproval {SMAppService.openSystemSettingsLoginItems()}
            else if login.status == .enabled {try login.unregister()}
            else {try login.register()}
        } catch {NSAlert(error:error).runModal()}
    }
    @objc func quit(){NSApp.terminate(nil)}
}
let controller=Controller()
let application=NSApplication.shared
application.delegate=controller
application.run()
