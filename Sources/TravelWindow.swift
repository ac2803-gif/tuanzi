import AppKit
import WebKit

// No background web view is needed. The saved departure and return dates let
// the page settle completed trips the next time the user opens the journal.
@MainActor
final class TravelWindow: NSObject, NSWindowDelegate, WKScriptMessageHandler {
    private static let saveKey = "tuanzi.travel.v1"
    private var window: NSWindow?
    private var browser: WKWebView?
    private var snapshot: TravelSnapshot?
    var changed: (() -> Void)?
    var outfit: Outfit { snapshot?.outfit ?? Outfit() }
    var hasGift: Bool { snapshot?.hasGift(at:Date()) ?? false }

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey:Self.saveKey) {
            snapshot = try? JSONDecoder().decode(TravelSnapshot.self,from:data)
        }
    }

    func show() {
        if let window = window {
            NSApp.activate(ignoringOtherApps:true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        guard let page = Bundle.main.url(forResource:"Travel",withExtension:"html") else { return }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let controller = config.userContentController
        controller.add(self,name:"trip")
        if let data = UserDefaults.standard.data(forKey:Self.saveKey) {
            // Only base64 crosses the source boundary. The page validates the save.
            let source = "window.travelSave = atob('" + data.base64EncodedString() + "')"
            controller.addUserScript(WKUserScript(source:source,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        }
        let view = WKWebView(frame:.zero,configuration:config)
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width:1040,height:740)
        let size = NSSize(width:min(screen.width-30,1030),height:min(screen.height-50,680))
        let journal = NSWindow(contentRect:NSRect(origin:.zero,size:size),
                               styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        journal.title = "团子去旅行"
        journal.isReleasedWhenClosed = false
        journal.delegate = self
        journal.contentView = view
        journal.contentMinSize = NSSize(width:340,height:340)
        journal.center()
        journal.setFrameAutosaveName("TuanziTravel")
        window = journal
        browser = view
        view.loadFileURL(page,allowingReadAccessTo:page)
        NSApp.activate(ignoringOtherApps:true)
        journal.makeKeyAndOrderFront(nil)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.webView === browser,
              let json = message.body as? String, json.utf8.count < 32768,
              let data = json.data(using:.utf8),
              let update = try? JSONDecoder().decode(TravelSnapshot.self,from:data) else { return }
        UserDefaults.standard.set(data,forKey:Self.saveKey)
        snapshot = update
        changed?()
    }

    func windowWillClose(_ notification: Notification) {
        browser?.configuration.userContentController.removeScriptMessageHandler(forName:"trip")
        browser = nil
        window = nil
    }
}
