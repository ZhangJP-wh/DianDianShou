import Cocoa
import ServiceManagement
import ApplicationServices

final class Settings: NSWindow {
    private let headline = NSTextField(labelWithString:"")
    private let detail = NSTextField(labelWithString:"")
    private let menuBar = NSButton(checkboxWithTitle:"显示菜单栏图标",target:nil,action:nil)
    private let autoStart = NSButton(checkboxWithTitle:"登录时启动",target:nil,action:nil)
    private let mode = NSSegmentedControl(labels:["最小化窗口","隐藏整个应用"],trackingMode:.selectOne,target:nil,action:nil)
    private let pauseButton = NSButton(title:"暂停",target:nil,action:nil)
    private let access = NSButton(title:"打开辅助功能设置…",target:nil,action:nil)
    private let exclusions = NSPopUpButton(frame:.zero,pullsDown:true)

    init(owner:Controller) {
        super.init(contentRect:NSRect(x:0,y:0,width:448,height:358),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        title="点点收设置"
        isReleasedWhenClosed=false
        collectionBehavior = [.moveToActiveSpace]
        func place(_ v:NSView,_ x:Int,_ y:Int,_ width:Int,_ height:Int) {
            v.frame=NSRect(x:x,y:y,width:width,height:height)
            contentView?.addSubview(v)
        }
        func bind(_ v:NSControl,_ action:Selector) {v.target=owner;v.action=action}
        func rule(_ y:Int) {
            let line=NSBox();line.boxType = .separator
            place(line,24,y,400,1)
        }
        let logo=NSImageView()
        logo.image=NSApp.applicationIconImage
        logo.imageScaling = .scaleProportionallyUpOrDown
        place(logo,16,274,72,72)
        headline.font = .systemFont(ofSize:18,weight:.semibold)
        place(headline,98,313,310,26)
        detail.font = .systemFont(ofSize:12)
        detail.textColor = .secondaryLabelColor
        place(detail,98,289,332,20)
        bind(access,#selector(Controller.permission))
        place(access,92,251,176,32)
        bind(pauseButton,#selector(Controller.pause))
        place(pauseButton,324,251,104,32)
        rule(239)
        place(NSTextField(labelWithString:"再次点击时"),26,199,105,22)
        bind(mode,#selector(Controller.selectMode(_:)))
        place(mode,173,195,252,32)
        bind(autoStart,#selector(Controller.startup))
        place(autoStart,25,158,185,24)
        bind(menuBar,#selector(Controller.showIcon(_:)))
        place(menuBar,221,158,201,24)
        place(NSTextField(labelWithString:"排除应用"),26,113,100,22)
        place(exclusions,173,109,252,32)
        rule(93)
        let hint=NSTextField(labelWithString:"关闭窗口后仍在后台运行。双击「应用程序」中的点点收可再次打开。")
        hint.font = .systemFont(ofSize:12)
        hint.textColor = .secondaryLabelColor
        place(hint,24,60,408,20)
        place(NSButton(title:"退出点点收",target:owner,action:#selector(Controller.quit)),18,15,113,34)
        let done=NSButton(title:"完成",target:self,action:#selector(performClose(_:)))
        done.keyEquivalent="\r"
        place(done,340,15,89,34)
        center()
    }

    func populate(_ owner:Controller) {
        let menu=NSMenu()
        menu.addItem(withTitle:"已排除 \(owner.excluded.count) 个应用 · 选择…",action:nil,keyEquivalent:"")
        owner.fillExclusions(menu)
        exclusions.menu=menu
    }

    func refresh(_ owner:Controller) {
        let trusted=AXIsProcessTrusted()
        headline.stringValue="●  "+owner.status
        headline.textColor = !trusted ? .systemOrange : owner.paused ? .secondaryLabelColor : owner.listening ? .systemGreen : .systemRed
        detail.stringValue = !trusted ? "请在系统设置中允许点点收控制窗口。" :
            owner.paused ? "已暂停收放，点击「继续使用」即可恢复。" :
            owner.listening ? "正在监听程序坞点击，可收起或恢复窗口。" : "正在自动重试。若持续失败，请检查权限并重启。"
        access.isHidden=trusted && (owner.listening || owner.paused)
        pauseButton.title=owner.paused ? "继续使用":"暂停"
        mode.selectedSegment=prefs.bool(forKey:"hide") ? 1:0
        menuBar.state=owner.icon.isVisible ? .on:.off
        let state=login.status
        autoStart.title=state == .requiresApproval ? "登录时启动（待批准）":"登录时启动"
        autoStart.state=state == .enabled ? .on:.off
    }
}
