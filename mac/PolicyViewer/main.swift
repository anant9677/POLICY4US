// PolicyViewer -- a tiny native window for POLICY4US.
// Compiled by build_dmg.sh and bundled into the .app (Contents/Resources/PolicyViewer).
// Shows the running Shiny app in its OWN window via WKWebView -- no dependency
// on Chrome/Edge/Brave/Chromium being installed (open_window.sh's old fallback
// used their --app= kiosk flag, but on a Mac with only Safari/Firefox that
// fell through to `open $URL`, which launches the app in a normal browser
// tab with an address bar -- not "its own window". This never touches the
// system's default browser at all.
import Cocoa
import WebKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let urlString = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "http://127.0.0.1"
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 920)
        let width = min(1440, screen.width - 80)
        let height = min(920, screen.height - 80)
        let rect = NSRect(x: 0, y: 0, width: width, height: height)

        window = NSWindow(contentRect: rect,
                           styleMask: [.titled, .closable, .miniaturizable, .resizable],
                           backing: .buffered, defer: false)
        window.title = "POLICY4US"
        window.center()
        window.delegate = self
        window.minSize = NSSize(width: 900, height: 600)

        let config = WKWebViewConfiguration()
        let webView = WKWebView(frame: rect, configuration: config)
        window.contentView = webView
        if let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.terminate(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}

let app = NSApplication.shared
// .accessory, not .regular: PolicyViewer is launched as a helper process
// from inside the already-running POLICY4US.app (which already owns the
// branded Dock icon from Info.plist/icns). .regular would make PolicyViewer
// register its own, separate, unbranded Dock/Launchpad entry -- the "exe
// icon next to the app icon" bug. .accessory still shows and activates the
// window normally; it just doesn't create a second Dock presence.
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
