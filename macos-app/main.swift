import Cocoa
import WebKit

// Floating panels can receive a secondary click without becoming key.
final class PetWebView: WKWebView {
    var miniMode = true
    override func rightMouseDown(with event:NSEvent) {
        guard miniMode else {super.rightMouseDown(with:event);return}
        let point=convert(event.locationInWindow,from:nil)
        let y=isFlipped ? point.y : bounds.height-point.y
        evaluateJavaScript("window.petAtPoint?.("+String(Double(point.x))+","+String(Double(y))+")")
    }
}

final class Companion: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var window: NSPanel!
    var web: PetWebView!
    var monitor: Monitor?
    var statusItem: NSStatusItem!
    let verifyingLogs=CommandLine.arguments.contains("--verify-logs")
    var mini=true
    var listening=true
    var status=""
    var miniOrigin: NSPoint?
    var lastMouse=NSEvent.mouseLocation
    var latest: Board?
    var muted = UserDefaults.standard.bool(forKey:"silentAlerts")
    var seenAlerts = Set<String>()
    var dismissed = AlertDismissals(defaults: {
        if CommandLine.arguments.contains("--verify-logs"),let suite=ProcessInfo.processInfo.environment["SHENSHEN_QA_SUITE"],suite.hasPrefix("local.shenshen.qa.") {return UserDefaults(suiteName:suite) ?? .standard}
        return .standard
    }())
    var lastRewardIDs = UserDefaults.standard.stringArray(forKey:"rewardIDs") ?? []
    func publish(_ board: Board) {
        latest=board
        guard listening else {return}
        let cards=board.cards.filter{!dismissed.contains($0.id+"/"+$0.turn+"/"+$0.state)}
        let alerts=Set(cards.filter{["waiting","failed"].contains($0.state)}.map{$0.id+"/"+$0.turn+"/"+$0.state})
        if !verifyingLogs && !muted && !alerts.subtracting(seenAlerts).isEmpty { NSSound(named:"Pop")?.play() }
        seenAlerts=alerts
        statusItem.button?.title=alerts.isEmpty ? "鲸" : "鲸 · "+String(alerts.count)
        let newRewards=board.rewards.filter{!lastRewardIDs.contains($0)}
        if !verifyingLogs && !newRewards.isEmpty {
            lastRewardIDs=Array((lastRewardIDs+newRewards).suffix(2048))
            UserDefaults.standard.set(lastRewardIDs,forKey:"rewardIDs")
            let points=UserDefaults.standard.integer(forKey:"affinity")+newRewards.count
            UserDefaults.standard.set(points,forKey:"affinity");js("syncAffinity("+String(points)+",true)")
        }
        let view=Board(cards:cards,rewards:newRewards,connected:board.connected)
        guard let data=try? JSONEncoder().encode(view),let json=String(data:data,encoding:.utf8) else{return}
        js("receiveBoard("+json+")")
    }
    @objc func sound(_ item:NSMenuItem){
        muted.toggle();item.state=muted ? .off : .on
        UserDefaults.standard.set(muted,forKey:"silentAlerts")
    }
    func feedback(_ card:SessionCard,_ message:String,folder:Bool=false,resume:Bool=false) {
        js("cardFeedback("+quoted(card.id)+","+quoted(message)+","+String(folder)+","+String(resume)+")")
    }
    func directory(_ card:SessionCard)->URL? {
        var isDirectory:ObjCBool=false
        guard card.directory.hasPrefix("/"),FileManager.default.fileExists(atPath:card.directory,isDirectory:&isDirectory),isDirectory.boolValue else{return nil}
        return URL(fileURLWithPath:card.directory,isDirectory:true)
    }
    func openChat(_ card:SessionCard){
        let cli = !card.origin.contains("desktop") && ["cli","terminal","vscode","cursor","iterm"].contains(where:card.origin.contains)
        let folder=directory(card) != nil
        if !cli,UUID(uuidString:card.thread) != nil,let url=URL(string:"codex://threads/"+card.thread),NSWorkspace.shared.open(url) {
            feedback(card,"已请求打开 Codex 会话",folder:folder);return
        }
        feedback(card,"在项目终端运行 "+resumeCommand(card),folder:folder,resume:true)
    }
    func resumeCommand(_ card:SessionCard)->String {
        let safe=card.thread.range(of:#"^[A-Za-z0-9][A-Za-z0-9_-]{0,127}$"#,options:.regularExpression) != nil
        return safe ? "codex resume "+card.thread : "codex resume"
    }
    let miniSize=NSSize(width:252,height:288)
    func miniFrame(in bounds:NSRect,origin:NSPoint?=nil)->NSRect {
        let size=NSSize(width:min(miniSize.width,bounds.width),height:min(miniSize.height,bounds.height))
        let proposed=origin ?? NSPoint(x:bounds.maxX-size.width-18,y:bounds.minY+25)
        return NSRect(x:min(max(bounds.minX,proposed.x),bounds.maxX-size.width),y:min(max(bounds.minY,proposed.y),bounds.maxY-size.height),width:size.width,height:size.height)
    }
    func applicationDidChangeScreenParameters(_ notification:Notification) {
        guard mini,let window,let screen=window.screen ?? NSScreen.main else{return}
        window.setFrame(miniFrame(in:screen.visibleFrame,origin:window.frame.origin),display:true)
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        let config=WKWebViewConfiguration()
        config.userContentController.add(self,name:"desktop")
        web=PetWebView(frame:.zero,configuration:config)
        web.setValue(false, forKey:"drawsBackground")
        web.navigationDelegate=self
        let visible=NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1000,height:800)
        let rect=miniFrame(in:visible)
        window=NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        window.isFloatingPanel=true;window.level = .floating;window.isOpaque=false
        window.backgroundColor = .clear;window.hasShadow=false;window.hidesOnDeactivate=false
        window.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary];window.contentView=web
        window.orderFrontRegardless()
        Timer.scheduledTimer(withTimeInterval:0.10,repeats:true){[weak self] _ in
            guard let self,self.mini else{return}
            let point=NSEvent.mouseLocation
            var args=""
            if point != self.lastMouse {
                self.lastMouse=point
                let f=self.window.frame,dx=point.x-f.midX,dy=f.minY+f.height*0.47-point.y
                if hypot(dx,dy)<190 {args=String(Double(dx))+","+String(Double(dy))}
            }
            self.js("window.miniPulse?.("+args+")")
        }
        statusItem=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        statusItem.button?.title="鲸"
        let menu=NSMenu()
        for (title,selector) in [("桌宠 / 互动面板",#selector(toggle)),("摸摸深深",#selector(petShenshen)),("Codex 状态联动",#selector(listen(_:))),("提醒音",#selector(sound(_:))),("退出深深",#selector(quit))] {
            let item=menu.addItem(withTitle:title,action:selector,keyEquivalent:"");item.target=self
            if selector == #selector(listen(_:)) {item.state = .on}; if selector == #selector(sound(_:)) {item.state = muted ? .off : .on}
        }
        statusItem.menu=menu
        guard let url=Bundle.main.url(forResource:"companion",withExtension:"html") else {return}
        web.loadFileURL(url,allowingReadAccessTo:url)
    }
    func js(_ s:String){web.evaluateJavaScript(s,completionHandler:nil)}
    func quoted(_ s:String)->String { String(data:try! JSONEncoder().encode(s),encoding:.utf8)! }
    func verifyWindow() {
        func check(_ expectation:String,_ attempt:Int=0,_ next:@escaping () -> Void) {
            web.evaluateJavaScript(expectation) { result,error in
                if result as? Bool == true { next();return }
                if attempt>=80 { fputs("Desktop check failed: "+expectation+" "+String(describing:error)+"\n",stderr);exit(3) }
                DispatchQueue.main.asyncAfter(deadline:.now()+0.15){check(expectation,attempt+1,next)}
            }
        }
        check("ready && document.body.classList.contains('mini')") {
            self.web.evaluateJavaScript("(()=>{const b=actor.getBoundingClientRect();return [b.x+b.width/2,b.y+b.height/2]})()"){ result,_ in
                guard let xy=result as? [Double],xy.count==2 else{exit(3)}
                let p=NSPoint(x:xy[0],y:self.web.isFlipped ? xy[1] : self.web.bounds.height-xy[1])
                guard let click=NSEvent.mouseEvent(with:.rightMouseDown,location:self.web.convert(p,to:nil),
                    modifierFlags:[],timestamp:0,windowNumber:self.window.windowNumber,context:nil,
                    eventNumber:1,clickCount:1,pressure:1) else{exit(3)}
                self.web.rightMouseDown(with:click)
                check("pet.action==='wave' && !pet.fed") {
                    self.js("receiveHost('start');receiveHost('token')")
                    check("pet.action==='chew'") {
                        self.web.rightMouseDown(with:click)
                        check("pet.action==='petBowl'") {
                            self.js("receiveHost('waiting')")
                            check("pet.action==='waitingBowl' || pet.action==='waitingBowlHold'") {
                                func finish(){
                                    self.toggle()
                                    check("!document.body.classList.contains('mini')") {
                                        print("PASS: native WebKit render, mini right-click empty/holding bowl, working, waiting and panel")
                                        NSApp.terminate(nil)
                                    }
                                }
                                if let path=ProcessInfo.processInfo.environment["SHENSHEN_QA_SNAPSHOT"] {
                                    self.web.takeSnapshot(with:nil){image,_ in
                                        guard let tiff=image?.tiffRepresentation,let data=NSBitmapImageRep(data:tiff)?.representation(using:.png,properties:[:]) else{exit(3)}
                                        do {try data.write(to:URL(fileURLWithPath:path));finish()} catch {exit(3)}
                                    }
                                } else {finish()}
                            }
                        }
                    }
                }
            }
        }
    }
    func verifyLogs(attempt:Int=0) {
        let restarted=CommandLine.arguments.contains("--verify-dismissed")
        let orphan=CommandLine.arguments.contains("--verify-orphan")
        let predicate=orphan ? "ready && liveBoard?.connected===true && hostCards.length===0 && pet.mode==='idle' && pet.lastIdle!=='' && pet.action===pet.lastIdle" : restarted
          ? "ready && hostCards.length===1 && hostCards[0].state==='review'"
          : "ready && hostCards.length===4 && hostCards.some(c=>c.state==='stale') && hostCards[0].state==='waiting' && hostCards.some(c=>c.agent && c.state==='review') && !document.querySelector('#miniCard').hidden"
        web.evaluateJavaScript(predicate) { result,_ in
            if result as? Bool==true {
                if orphan {
                    print("PASS: abandoned 25-minute-old log released mini into automatic daily activity")
                    NSApp.terminate(nil);return
                }
                if restarted {
                    if let suite=ProcessInfo.processInfo.environment["SHENSHEN_QA_SUITE"],suite.hasPrefix("local.shenshen.qa.") {UserDefaults.standard.removePersistentDomain(forName:suite)}
                    print("PASS: failed, waiting and stale dismissals survive relaunch");NSApp.terminate(nil);return
                }
                guard let screen=self.window.screen,screen.visibleFrame.contains(self.window.frame) else {exit(4)}
                self.js("document.querySelector('#miniOpen').click()")
                self.awaitUI("document.querySelector('#miniFeedback').textContent.includes('codex resume') && !document.querySelector('#miniFolder').hidden && !document.querySelector('#miniResume').hidden && Math.abs(miniResume.getBoundingClientRect().top-miniFolder.getBoundingClientRect().top)<1 && miniCard.getBoundingClientRect().bottom<=document.querySelector('canvas').getBoundingClientRect().top+1"){
                    self.js("document.querySelector('#miniResume').click()")
                    self.awaitUI("document.querySelector('#miniFeedback').textContent.includes('已复制恢复命令')"){
                    guard let card=self.latest?.cards.first else{exit(4)}
                    let pb=NSPasteboard(name:.init("local.shenshen.qa."+card.id))
                    guard pb.string(forType:.string)==self.resumeCommand(card) else{exit(4)}
                    pb.releaseGlobally()

                    // Exercise both clicks through the same handler used by the floating body.
                    self.js("press={dragged:false};actor.onpointerup();press={dragged:false};actor.onpointerup()")
                    self.awaitUI("!document.body.classList.contains('mini') && document.querySelector('#queue').innerText.includes('pytest -q')"){
                        self.js("document.querySelector('#queue article[data-id='+JSON.stringify(hostCards.find(c=>c.state==='stale').id)+'] button:nth-of-type(3)').click()")
                        self.awaitUI("hostCards.length===3"){
                            self.js("hostAction('dismissAlert',hostCards.find(c=>c.state==='failed').id)")
                            self.awaitUI("hostCards.length===2"){
                                self.toggle()
                                self.js("document.querySelector('#miniDismiss').click()")
                                self.awaitUI("hostCards.length===1 && pet.mode==='review'"){
                                    self.listen(NSMenuItem());guard self.statusItem.button?.title=="鲸" else{exit(4)}
                                    print("PASS: floating geometry, CLI actions, history expiry, panel and mini dismissals")
                                    NSApp.terminate(nil)
                                }
                            }
                        }
                    }
                }
                }
            } else if attempt<120 {DispatchQueue.main.asyncAfter(deadline:.now()+0.15){self.verifyLogs(attempt:attempt+1)}}
            else {
                self.web.evaluateJavaScript("JSON.stringify([ready,liveBoard?.connected,hostCards.map(c=>c.state),pet.mode,pet.action,pet.lastIdle,pet.time,pet.idleSince,performance.now(),document.visibilityState])"){ snapshot,error in
                    fputs("Desktop verification timed out: "+(snapshot as? String ?? error?.localizedDescription ?? "no snapshot")+"\n",stderr);exit(4)
                }
            }
        }
    }
    func awaitUI(_ predicate:String,_ attempt:Int=0,_ next:@escaping()->Void) {
        web.evaluateJavaScript(predicate){ result,_ in
            if result as? Bool==true {next()}
            else if attempt<80 {DispatchQueue.main.asyncAfter(deadline:.now()+0.1){self.awaitUI(predicate,attempt+1,next)}}
            else {fputs("UI assertion timed out: "+predicate+"\n",stderr);exit(4)}
        }
    }
    @objc func petShenshen(){js("receiveHost('pet')")}
    @objc func quit(){NSApp.terminate(nil)}
    @objc func listen(_ item:NSMenuItem){
        listening.toggle();item.state=listening ? .on : .off
        js("setNativeStatus("+quoted(listening ? status : "联动已暂停")+")")
        if !listening {statusItem.button?.title="鲸";js("receiveBoard({cards:[],rewards:[],connected:false});setNativeStatus('联动已暂停')")}
        else if let board=latest {publish(Board(cards:board.cards,rewards:[],connected:board.connected))}

    }
    @objc func toggle(){
        let bounds=(window.screen ?? NSScreen.main)?.visibleFrame ?? window.frame
        if mini {
            miniOrigin=window.frame.origin
            let w=min(1030,bounds.width-20),h=min(790,bounds.height-20)
            window.setFrame(NSRect(x:bounds.midX-w/2,y:bounds.midY-h/2,width:w,height:h),display:true)
        } else {
            window.setFrame(miniFrame(in:bounds,origin:miniOrigin),display:true)
        }
        mini.toggle();web.miniMode=mini;window.hasShadow = !mini
        js("setNativeLayout("+String(mini)+")");window.orderFrontRegardless()
    }
    func userContentController(_ c:WKUserContentController,didReceive message:WKScriptMessage){
        guard message.frameInfo.isMainFrame,let m=message.body as? [String:Any],let kind=m["kind"] as? String else{return}
        switch kind {
        case "ready":
            let n=UserDefaults.standard.integer(forKey:"affinity")
            js("window.doubleClickMs="+String(Int(NSEvent.doubleClickInterval*1000))+";syncAffinity("+String(n)+");setNativeLayout("+String(mini)+")")
            if CommandLine.arguments.contains("--verify-render") {verifyWindow();return}
            if monitor == nil {
                monitor=Monitor { [weak self] board in DispatchQueue.main.async { self?.publish(board) } }
                monitor?.start()
                if verifyingLogs {verifyLogs()}
            }
        case "openChat","openProject","copyError","copyResume","dismissAlert":
            guard let id=m["id"] as? String,let card=latest?.cards.first(where:{$0.id==id}) else{return}
            if kind=="openChat" {openChat(card)}
            if kind=="openProject",let dir=directory(card) {feedback(card,NSWorkspace.shared.open(dir) ? "已打开项目目录" : "无法打开项目目录")}
            if kind=="copyResume" {
                let command=resumeCommand(card)
                let pasteboard=verifyingLogs ? NSPasteboard(name:.init("local.shenshen.qa."+card.id)) : .general
                pasteboard.clearContents()
                let ok=pasteboard.setString(command,forType:.string)
                feedback(card,ok ? "已复制恢复命令" : command,folder:directory(card) != nil,resume:true)
            }
            if kind=="copyError" && !card.error.isEmpty {
                NSPasteboard.general.clearContents()
                feedback(card,NSPasteboard.general.setString(card.error,forType:.string) ? "已复制" : "可选中复制："+card.error)
            }
            if kind=="dismissAlert",["failed","stale","waiting"].contains(card.state),m["turn"] as? String==card.turn,m["state"] as? String==card.state,let board=latest {dismissed.record(card.id+"/"+card.turn+"/"+card.state);publish(Board(cards:board.cards,rewards:[],connected:board.connected))}
        case "toggle": toggle()
        case "feedCredit":
            let total=UserDefaults.standard.integer(forKey:"affinity")+1
            UserDefaults.standard.set(total,forKey:"affinity");js("syncAffinity("+String(total)+")")
        case "walk":
            if mini, let dx=m["x"] as? Double, let bounds=window.screen?.visibleFrame {
                let f=window.frame
                let x=min(max(bounds.minX,f.minX+dx),bounds.maxX-f.width)
                window.setFrameOrigin(NSPoint(x:x,y:f.minY))
                if x != f.minX+dx { js("turnFromEdge("+quoted(dx>0 ? "walkL" : "walkR")+")") }
            }
        case "drag":
            if mini,let x=m["x"] as? Double,let y=m["y"] as? Double{
                let p=window.frame.origin; window.setFrameOrigin(NSPoint(x:p.x+x,y:p.y-y))
            }
        default:break
        }
    }
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
        decisionHandler(action.request.url?.isFileURL == true ? .allow : .cancel)
    }
}
let app=NSApplication.shared
let delegate=Companion()
app.setActivationPolicy(.accessory);app.delegate=delegate;app.run()
