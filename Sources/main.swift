import AppKit

final class DogView: NSView {
    var index = 16, facing = -1, lift = 0
    var motion: PugMotion? = Greeting().key
    var outfit = Outfit()
    private var hitMask: Silhouette?
    func invalidateShape() {
        hitMask = nil
        needsDisplay = true
    }
    func containsDog(_ point: NSPoint) -> Bool {
        guard bounds.contains(point) else { return false }
        if hitMask == nil {
            hitMask = Silhouette(index:index, facing:facing, lift:lift, motion:motion, outfit:outfit)
        }
        return hitMask!.contains(x:point.x/bounds.width,y:point.y/bounds.height)
    }
    var decoration: Decoration?
    var emoji = ""
    weak var host: DesktopPet?
    private var anchor = NSPoint.zero
    private var start = NSPoint.zero
    private var dragging = false
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        cg.clear(bounds)
        Pug.draw(index,in:cg,size:bounds.size,facing:facing,lift:lift,motion:motion,decoration:decoration,outfit:outfit)
        if !emoji.isEmpty {
            let d = bounds.width * 0.22
            let anchor: CGFloat = outfit.hat.isEmpty ? 0.40 : 0.78
            let x = bounds.width * (facing < 0 ? anchor : 1-anchor)
            let rect = NSRect(x:x-d/2,y:bounds.maxY-d*1.25,width:d,height:d)
            let bubble = NSBezierPath(ovalIn:rect)
            NSColor(calibratedRed:1,green:0.99,blue:0.93,alpha:1).setFill()
            bubble.fill()
            NSColor(calibratedRed:0.33,green:0.13,blue:0.24,alpha:1).setStroke()
            bubble.lineWidth = max(1,d/28)
            bubble.stroke()
            let font = NSFont.systemFont(ofSize:d*0.62)
            let icon = NSAttributedString(string:emoji,attributes:[.font:font])
            let size = icon.size()
            icon.draw(at:NSPoint(x:x-size.width/2,y:rect.midY-size.height/2))
        }
    }
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with: event); return }
        guard let host = host else { return }
        host.pressed = true
        anchor = NSEvent.mouseLocation
        start = host.origin
        dragging = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let host = host, host.pressed else { return }
        let pt = NSEvent.mouseLocation
        let dx = pt.x - anchor.x, dy = pt.y - anchor.y
        if !dragging && hypot(dx,dy) > 3 {
            dragging = true
            host.action(.held)
        }
        if dragging { host.move(to:NSPoint(x:start.x+dx,y:start.y+dy),screen:host.screen(at:pt)) }
    }
    override func mouseUp(with event: NSEvent) {
        guard let host = host, host.pressed else { return }
        host.pressed = false
        if dragging { host.action(.stand) }
        else if event.clickCount >= 2 { host.action(.jump) }
        else { host.careFor(.pet) }
        dragging = false
    }
    override func rightMouseDown(with event: NSEvent) {
        guard let host = host else { return }
        NSMenu.popUpContextMenu(host.menu(),with:event,for:self)
    }
}

@MainActor
final class DesktopPet: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var pet = Pet()
    let travel = TravelWindow()
    private var lastTravelCheck = 0.0
    private var giftIcon = false
    var pressed = false
    var pointer = HoverPointer()
    var followMouse = false
    var origin = NSPoint.zero
    let dog = DogView()
    let prefs = UserDefaults.standard
    var scale: CGFloat = 3
    var panel: NSPanel!
    var status: NSStatusItem!
    var timer: Timer?
    var lastSaved = ProcessInfo.processInfo.systemUptime
    var lastPat = -100.0
    var lastTime = ProcessInfo.processInfo.systemUptime
    var size: NSSize { NSSize(width:60*scale,height:66*scale) }

    func screen(at pt: NSPoint) -> NSScreen? {
        NSScreen.screens.first(where: { $0.frame.contains(pt) }) ?? NSScreen.main
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        prefs.register(defaults: ["scale":4,"roaming":false,"automatic":true,"emoji":true])
        for reminder in Reminder.allCases {
            prefs.register(defaults:[reminder.preference:true])
            if !prefs.bool(forKey:reminder.preference) { pet.companion.enabled.remove(reminder) }
        }
        scale = CGFloat(min(4,max(2,prefs.integer(forKey:"scale"))))
        pet.care = CareState.load(prefs)
        pet.automatic = prefs.bool(forKey:"automatic")
        pet.roaming = prefs.bool(forKey:"roaming")
        panel = NSPanel(contentRect:NSRect(origin:.zero,size:size),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.title = "巴哥团子"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces,.ignoresCycle,.fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        dog.host = self
        panel.contentView = dog
        dog.frame = NSRect(origin:.zero,size:size)
        dog.setAccessibilityLabel("团子，悬停打招呼，单击摸头，双击跳跃，拖动搬家，右键打开菜单")
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"pawprint.fill",accessibilityDescription:"桌宠团子")
        if status.button?.image == nil { status.button?.title = "犬" }
        status.button?.toolTip = "桌宠团子"
        travel.changed = { [weak self] in self?.syncTravel() }
        syncTravel()
        let barMenu = NSMenu()
        barMenu.delegate = self
        status.menu = barMenu
        if let saved = prefs.string(forKey:"position"), let s = NSScreen.screens.first(where: { $0.frame.contains(NSPointFromString(saved)) }) {
            move(to:NSPointFromString(saved),screen:s)
        } else { home() }
        paint()
        panel.orderFrontRegardless()
        let timer = Timer(timeInterval:1/30.0,target:self,selector:#selector(update),userInfo:nil,repeats:true)
        timer.tolerance = 0.005
        RunLoop.main.add(timer,forMode:.common)
        self.timer = timer
    }
    func applicationWillTerminate(_ notification: Notification) {
        prefs.set(NSStringFromPoint(origin),forKey:"position")
        pet.care.save(prefs)
        timer?.invalidate()
    }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard panel != nil else { return }
        move(to:origin,screen:screen(at:origin))
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel != nil { panel.orderFrontRegardless() }
        return true
    }
    func move(to point: NSPoint, screen: NSScreen?) {
        guard let rect = screen?.visibleFrame else { return }
        origin = NSPoint(x:max(rect.minX,min(rect.maxX-size.width,point.x)),
                         y:max(rect.minY,min(rect.maxY-size.height,point.y)))
        panel.setFrameOrigin(NSPoint(x:origin.x.rounded(),y:origin.y.rounded()))
    }
    @objc func home() {
        guard let s = NSScreen.main else { return }
        move(to:NSPoint(x:s.visibleFrame.maxX-size.width-60,y:s.visibleFrame.minY+2),screen:s)
        panel.orderFrontRegardless()
    }
    func paint() {
        let emoji = prefs.bool(forKey:"emoji") ? pet.emoji : ""
        guard dog.emoji != emoji || dog.decoration != pet.decoration || dog.index != pet.frame || dog.facing != pet.facing || dog.lift != pet.lift || dog.motion != pet.motion else { return }
        dog.emoji = emoji
        dog.decoration = pet.decoration
        dog.index = pet.frame
        dog.facing = pet.facing
        dog.lift = pet.lift
        dog.motion = pet.motion
        dog.invalidateShape()
    }
    private func syncTravel() {
        if dog.outfit != travel.outfit {
            dog.outfit = travel.outfit
            dog.invalidateShape()
        }
        guard giftIcon != travel.hasGift else { return }
        giftIcon = travel.hasGift
        let label = giftIcon ? "团子带回了旅行礼物" : "桌宠团子"
        status.button?.image = NSImage(systemSymbolName:giftIcon ? "gift.fill" : "pawprint.fill",accessibilityDescription:label)
        status.button?.toolTip = label
    }
    @objc func openTravel() { travel.show() }
    func action(_ pose: Pose, hold: Bool = false) {
        pointer = HoverPointer()
        pet.request(pose,hold:hold)
        paint()
    }
    @objc func update() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(0.15,max(0,now-lastTime))
        lastTime = now
        if now-lastTravelCheck >= 1 { lastTravelCheck=now; syncTravel() }
        guard panel.isVisible, !pressed else { return }
        let mouse = NSEvent.mouseLocation
        let local = dog.convert(panel.convertPoint(fromScreen:mouse),from:nil)
        let hit = dog.containsDog(local)
        let inside = pointer.observe(local, hit:hit, dt:dt)
        if now-lastSaved >= 30 { pet.care.save(prefs); lastSaved=now }
        let onScreen = panel.screen?.visibleFrame.contains(mouse) ?? false
        if followMouse || pet.chasing {
            pet.trackCursor(offset:Double((local.x-size.width/2)/size.width),
                            enabled:followMouse && onScreen && !inside)
        }
        let factor = Double(scale)/3
        let offset = onScreen ? Double(local.x-size.width/2)/factor : nil
        let dx = pet.tick(dt,hovering:inside,cursorOffset:offset) * factor
        if dx != 0 {
            let candidate = origin.x+CGFloat(dx)
            move(to:NSPoint(x:candidate,y:origin.y),screen:panel.screen ?? NSScreen.main)
            if abs(candidate-origin.x) > 0.001 { pet.reverse() }
        }
        paint()
    }
    func careFor(_ task: CareAction) {
        let now = ProcessInfo.processInfo.systemUptime
        if task == .pet && now-lastPat < 0.45 { return }
        if task == .pet { lastPat=now }
        pointer = HoverPointer()
        panel.orderFrontRegardless()
        pet.interact(task)
        pet.care.save(prefs)
        paint()
    }
    @objc func interact(_ item:NSMenuItem) {
        if let key = item.representedObject as? String, let task = CareAction(rawValue:key) { careFor(task) }
    }
    @objc func toggleEmoji() {
        prefs.set(!prefs.bool(forKey:"emoji"),forKey:"emoji")
        paint()
    }
    @objc func toggleReminder(_ item: NSMenuItem) {
        guard let key = item.representedObject as? String, let reminder = Reminder(rawValue:key) else { return }
        if pet.companion.enabled.contains(reminder) { pet.companion.enabled.remove(reminder) }
        else { pet.companion.enabled.insert(reminder) }
        prefs.set(pet.companion.enabled.contains(reminder),forKey:reminder.preference)
    }
    @objc func choose(_ sender: NSMenuItem) {
        guard let pose = Pose(rawValue:sender.tag) else { return }
        panel.orderFrontRegardless()
        action(pose,hold:pose == .sleep || pose == .curl)
    }
    @objc func toggleAutomatic() {
        pet.automatic.toggle()
        prefs.set(pet.automatic,forKey:"automatic")
        paint()
    }
    @objc func follow() {
        followMouse.toggle()
        action(.stand)
    }
    @objc func roam() {
        pet.roaming.toggle()
        prefs.set(pet.roaming,forKey:"roaming")
        if !pet.roaming && pet.pose == .walk { action(.stand) }
    }
    @objc func resize(_ item: NSMenuItem) {
        let s = panel.screen
        let x = origin.x + size.width/2
        scale = CGFloat(item.tag)
        prefs.set(item.tag,forKey:"scale")
        panel.setContentSize(size)
        dog.needsDisplay = true
        move(to:NSPoint(x:x-size.width/2,y:origin.y),screen:s)
        paint()
    }
    @objc func toggle() {
        pointer = HoverPointer()
        if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }
    @objc func quit() { NSApp.terminate(nil) }
    func menuNeedsUpdate(_ menu: NSMenu) { populate(menu) }
    func menu() -> NSMenu { let menu = NSMenu(); populate(menu); return menu }
    func populate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String,_ selector: Selector,_ check: Bool = false,_ tag: Int = 0) {
            let item = menu.addItem(withTitle:title,action:selector,keyEquivalent:"")
            item.target = self
            item.state = check ? .on : .off
            item.tag = tag
        }
        let state = pet.care
        let mood = pet.asleep ? "睡梦中" : pet.mood.rawValue
        menu.addItem(withTitle:"团子   ·   \(mood)   ·   \(state.rank)",action:nil,keyEquivalent:"")
        func value(_ v:Double) -> Int { Int(v.rounded()) }
        menu.addItem(withTitle:"饱腹 \(value(state.fullness))    精力 \(value(state.energy))    开心 \(value(state.joy))",action:nil,keyEquivalent:"")
        let progress = state.knowsTrick ? "已学会击掌" : "再攒 \(10-state.bond) 点学会击掌"
        menu.addItem(withTitle:"亲密度 \(state.bond)    ·    \(progress)",action:nil,keyEquivalent:"")
        menu.addItem(.separator())
        add(travel.hasGift ? "🎁 拆开旅行行李…" : "🎒 团子去旅行…",#selector(openTravel))
        menu.addItem(.separator())
        for item in CareAction.allCases where item != .highFive || state.knowsTrick {
            let name = item == .rest && pet.asleep ? "叫醒团子" : item.title
            let choice = menu.addItem(withTitle:name,action:#selector(interact(_:)),keyEquivalent:"")
            choice.target=self
            choice.representedObject=item.rawValue
        }
        menu.addItem(.separator())
        let actions = NSMenu(title:"动作")
        for pose in Pose.allCases where pose.rawValue < Pose.held.rawValue {
            let item = actions.addItem(withTitle:pose.title,action:#selector(choose(_:)),keyEquivalent:"")
            item.target = self
            item.tag = pose.rawValue
            item.state = pet.pose == pose ? .on : .off
        }
        let root = menu.addItem(withTitle:"动作",action:nil,keyEquivalent:"")
        root.submenu = actions
        add("表情回应",#selector(toggleEmoji),prefs.bool(forKey:"emoji"))
        add("沿水平方向追鼠标",#selector(follow),followMouse)
        add("自动活动",#selector(toggleAutomatic),pet.automatic)
        if pet.automatic {
            add("自由散步",#selector(roam),pet.roaming)
            let reminders = NSMenu(title:"桌面陪伴")
            for reminder in Reminder.allCases {
                let item = reminders.addItem(withTitle:reminder.title,action:#selector(toggleReminder(_:)),keyEquivalent:"")
                item.target = self
                item.representedObject = reminder.rawValue
                item.state = pet.companion.enabled.contains(reminder) ? .on : .off
            }
            menu.addItem(withTitle:"桌面陪伴",action:nil,keyEquivalent:"").submenu = reminders
        }
        menu.addItem(.separator())
        for (i,name) in ["小号","中号","大号"].enumerated() {
            add(name,#selector(resize(_:)),scale == CGFloat(i+2),i+2)
        }
        menu.addItem(.separator())
        add("回到右下角",#selector(home))
        add(panel.isVisible ? "暂时隐藏" : "显示团子",#selector(toggle))
        add("退出团子",#selector(quit))
    }
}

let app = NSApplication.shared
let desktopPet = DesktopPet()
app.setActivationPolicy(.accessory)
app.delegate = desktopPet
app.run()
