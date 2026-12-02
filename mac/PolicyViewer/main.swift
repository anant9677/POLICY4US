// PolicyViewer -- a tiny native window for POLICY4US.
// Compiled by build_dmg.sh and bundled into the .app (Contents/Resources/PolicyViewer).
// Shows the running Shiny app in its OWN window via WKWebView -- no dependency
// on Chrome/Edge/Brave/Chromium being installed (open_window.sh's old fallback
// used their --app= kiosk flag, but on a Mac with only Safari/Firefox that
// fell through to `open $URL`, which launches the app in a normal browser
// tab with an address bar -- not "its own window". This never touches the
// system's default browser at all.
//
// Two ways to invoke it (argv[1]):
//   - a literal URL ("http://127.0.0.1:1234")         -> loads it immediately.
//   - "@<path to a url file>" ("@/Users/x/.../url")    -> "wait mode": shows a
//     branded loading screen immediately, then polls that file every 0.3s
//     until it both exists and actually answers a request, and switches to
//     it. launcher_bundled.sh uses this to pre-launch PolicyViewer the
//     instant the app icon is double-clicked, rather than leaving the user
//     looking at nothing while R/Shiny cold-starts (which can take several
//     seconds the first time, loading all the analysis packages).
import Cocoa
import WebKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKUIDelegate {
    var window: NSWindow!
    var webView: WKWebView!
    var pollTimer: Timer?
    var waitFilePath: String?
    var elapsed: TimeInterval = 0
    var switched = false

    static let loadingHTML = """
    <!doctype html><html><head><meta charset="utf-8"><style>
    html,body{margin:0;height:100%;background:linear-gradient(180deg,#2B3A47,#1C2B36);
      display:flex;align-items:center;justify-content:center;
      font-family:-apple-system,'Segoe UI',system-ui,sans-serif;}
    .wrap{display:flex;flex-direction:column;align-items:center;gap:18px;}
    .word{font-family:ui-monospace,Menlo,monospace;font-weight:700;font-size:22px;color:#F7F6F2;letter-spacing:0.5px;}
    .word span.four{color:#5FB489;}
    .status{font-size:13px;color:#aebcc5;}
    </style></head><body>
    <div class="wrap">
      <div class="word">POLICY<span class="four">4</span>US</div>
      <div class="status">Starting the analysis engine&hellip;</div>
    </div>
    </body></html>
    """

    static let timeoutHTML = """
    <!doctype html><html><head><meta charset="utf-8"><style>
    html,body{margin:0;height:100%;background:#1C2B36;color:#F7F6F2;
      display:flex;align-items:center;justify-content:center;
      font-family:-apple-system,'Segoe UI',system-ui,sans-serif;text-align:center;}
    .wrap{max-width:420px;padding:24px;}
    .title{font-family:ui-monospace,Menlo,monospace;font-weight:700;font-size:18px;}
    .status{font-size:13px;color:#aebcc5;margin-top:12px;}
    </style></head><body>
    <div class="wrap">
      <div class="title">POLICY4US is taking longer than expected to start</div>
      <div class="status">Check ~/Library/Logs/POLICY4US.log for details, or quit and reopen the app.</div>
    </div>
    </body></html>
    """

    func applicationDidFinishLaunching(_ notification: Notification) {
        let arg = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "http://127.0.0.1"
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
        webView = WKWebView(frame: rect, configuration: config)
        webView.uiDelegate = self
        window.contentView = webView

        if arg.hasPrefix("@") {
            waitFilePath = String(arg.dropFirst())
            webView.loadHTMLString(AppDelegate.loadingHTML, baseURL: nil)
            pollTimer = Timer.scheduledTimer(timeInterval: 0.3, target: self,
                                              selector: #selector(pollForServer), userInfo: nil, repeats: true)
        } else if let url = URL(string: arg) {
            webView.load(URLRequest(url: url))
        }

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func pollForServer() {
        elapsed += 0.3
        guard !switched, let path = waitFilePath else { return }
        if elapsed > 60 {
            pollTimer?.invalidate()
            pollTimer = nil
            webView.loadHTMLString(AppDelegate.timeoutHTML, baseURL: nil)
            return
        }
        guard FileManager.default.fileExists(atPath: path),
              let contents = try? String(contentsOfFile: path, encoding: .utf8) else { return }
        let urlString = contents.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !urlString.isEmpty, let url = URL(string: urlString) else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 1.0
        let task = URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            guard let self = self else { return }
            if error == nil, let http = response as? HTTPURLResponse, http.statusCode < 500 {
                DispatchQueue.main.async {
                    guard !self.switched else { return }
                    self.switched = true
                    self.pollTimer?.invalidate()
                    self.pollTimer = nil
                    self.webView.load(URLRequest(url: url))
                }
            }
        }
        task.resume()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.terminate(nil)
    }

    // Without this, WKWebView silently does nothing when a Shiny
    // fileInput()'s "Choose files" button is clicked -- unlike Electron/
    // Chrome, WKWebView has no built-in file picker for <input type=file>;
    // the host app must supply one itself via WKUIDelegate.
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        // parameters.allowsDirectories is true when the originating
        // <input type=file webkitdirectory> (our "Choose folder" button)
        // requested a directory picker. We only need to hand WebKit back
        // the chosen FOLDER's URL -- WebCore's own FileListCreator then
        // recursively walks it off the main thread to build the JS-visible
        // FileList (skipping hidden files/symlinks), so no manual directory
        // walk is needed here.
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.canChooseFiles = !parameters.allowsDirectories
        panel.begin { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }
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
