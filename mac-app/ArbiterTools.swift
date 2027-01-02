// The arbiter tools page in a window of the app. It finds the exported files by itself.
// Part of Swiss-Manager for Mac, made by Amisu Abdulsemiu Omotoyosi. Licence: AGPL-3.0-or-later, see NOTICE.md.
import AppKit
import WebKit

/// The two files the arbiter saves with XML-Export. Only read, never changed.
enum Exports {
  struct Found: Equatable { var file: URL, date: Date, kind: String, name: String }
  /// "Players" or "Results" and the tournament's name, from the first lines. nil for any other file.
  static func look(_ file: URL) -> Found? {
    guard let h = try? FileHandle(forReadingFrom: file) else { return nil }
    defer { try? h.close() }
    let start = String(decoding: (try? h.read(upToCount: 1500)) ?? Data(), as: UTF8.self)
    guard let kind = ["Players", "Results"].first(where: { start.contains("<\($0)>") }) else { return nil }
    let name = start.range(of: "<Tournament [^>]*>", options: .regularExpression).map { String(start[$0]) } ?? ""
    if name.isEmpty { return nil }   // for example the file with results that the arbiter tools made
    return Found(file: file, date: modified(file), kind: kind, name: name)
  }
  /// The newest results, and the newest players of the same tournament.
  static func newest(in folder: URL = Paths.data) -> [Found] {
    let fm = FileManager.default, keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
    var all: [Found] = []
    for case let f as URL in fm.enumerator(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) ?? .init() where f.pathExtension.lowercased() == "xml" {
      if ((try? f.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) < 20_000_000, let x = look(f) { all.append(x) }
    }
    all.sort { $0.date > $1.date }
    guard let results = all.first(where: { $0.kind == "Results" }) else { return Array(all.prefix(1)) }
    let players = all.first { $0.kind == "Players" && $0.name == results.name } ?? all.first { $0.kind == "Players" }
    return [players, results].compactMap { $0 }
  }
}

final class ToolsWindow: NSWindow, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
  final class Hall: NSWindow { override var canBecomeKey: Bool { true }; override func cancelOperation(_ sender: Any?) { close() } }
  let web: WKWebView
  private let page: URL, folder: URL
  private(set) var hall: Hall?
  private(set) var door: PhoneDoor?
  private var timer: Timer?, sent: [Exports.Found] = [], waiting: [Exports.Found] = [], ready = false, looking = false, awake: NSObjectProtocol?, notes: [NSObjectProtocol] = []

  /// In the app, or next to it when the app runs from the project's folder.
  static var page: URL? {
    let near = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.deletingLastPathComponent().appendingPathComponent("../../arbiter-tools/index.html").standardizedFileURL
    return [Bundle.main.resourceURL?.appendingPathComponent("arbiter-tools/index.html"), near].compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0.path) }
  }
  /// test: keeps nothing on the Mac
  init?(folder: URL = Paths.data, test: Bool = false) {
    guard let page = Self.page else { return nil }
    self.page = page; self.folder = folder
    let c = WKWebViewConfiguration(); if test { c.websiteDataStore = .nonPersistent() }
    c.preferences.javaScriptCanOpenWindowsAutomatically = test
    web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1060, height: 720), configuration: c)
    super.init(contentRect: web.frame, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    title = "Arbiter tools"; isReleasedWhenClosed = false; minSize = NSSize(width: 640, height: 480); contentView = web; center(); if !test { setFrameAutosaveName("ArbiterTools") }
    web.navigationDelegate = self; web.uiDelegate = self
    c.userContentController.addUserScript(WKUserScript(source: "window.inApp = true", injectionTime: .atDocumentStart, forMainFrameOnly: true))
    c.userContentController.add(Weak(self), name: "app")
    web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
    timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.lookForFiles() }
  }
  /// WebKit keeps its message handler alive, so it may not hold the window itself.
  private final class Weak: NSObject, WKScriptMessageHandler {
    weak var to: WKScriptMessageHandler?
    init(_ to: WKScriptMessageHandler) { self.to = to }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) { to?.userContentController(c, didReceive: m) }
  }

  /// Gives the files to the page once they have stopped changing. The page shows them to the arbiter, not to the hall.
  func lookForFiles() {
    guard ready, !looking else { return }
    looking = true
    DispatchQueue.global(qos: .utility).async { [folder] in
      let now = Exports.newest(in: folder)
      DispatchQueue.main.async {
        self.looking = false
        defer { self.waiting = now }
        guard now.count == 2, now == self.waiting, now != self.sent else { return }
        let texts = now.compactMap { try? String(contentsOf: $0.file, encoding: .utf8) }
        guard texts.count == 2 else { return }
        self.sent = now
        self.web.callAsyncJavaScript("fromApp(files)", arguments: ["files": texts], in: nil, in: .page)
      }
    }
  }
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) { if w === web { ready = true; lookForFiles() } }
  func webViewWebContentProcessDidTerminate(_ w: WKWebView) { if w === web { ready = false; sent = []; door?.stop(); door = nil; w.reload() } }

  // Nothing but this page opens here. Other links open in the browser.
  func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    guard let u = a.request.url else { return decisionHandler(.cancel) }
    if u.isFileURL, u.path == page.path || u.standardizedFileURL.path == page.standardizedFileURL.path { return decisionHandler(.allow) }
    if u.scheme == "https", a.navigationType == .linkActivated { NSWorkspace.shared.open(u) }
    decisionHandler(.cancel)
  }
  func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
    guard let u = a.request.url else { return nil }
    guard u.isFileURL, u.fragment == "hall" else { if u.scheme == "https" { NSWorkspace.shared.open(u) }; return nil }
    closeHall()
    let other = NSScreen.screens.first { $0 != self.screen }, frame = other?.frame ?? NSRect(x: 0, y: 0, width: 960, height: 540)
    let h = Hall(contentRect: frame, styleMask: other == nil ? [.titled, .closable, .resizable, .miniaturizable] : .borderless, backing: .buffered, defer: false), v = WKWebView(frame: NSRect(origin: .zero, size: frame.size), configuration: c)
    h.title = "Hall screen"; h.isReleasedWhenClosed = false; h.contentView = v; v.uiDelegate = self; v.navigationDelegate = self
    if other == nil { h.center(); h.contentAspectRatio = NSSize(width: 16, height: 9); h.collectionBehavior = .fullScreenPrimary } else { h.level = .statusBar; h.setFrame(frame, display: true); h.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary] }
    hall = h; awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Showing the pairings in the hall")
    notes = [NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: h, queue: .main) { [weak self] _ in self?.hallClosed() }]
    // Without this, macOS would move the picture onto the arbiter's own screen when the cable comes out.
    if other != nil { let count = NSScreen.screens.count; notes.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
      if NSScreen.screens.count < count { self?.closeHall() } else if let s = self?.hall?.screen { self?.hall?.setFrame(s.frame, display: true) }
    }) }
    if isVisible { if other == nil { h.makeKeyAndOrderFront(nil) } else { h.orderFrontRegardless() } }
    return v
  }
  func webViewDidClose(_ w: WKWebView) { if w === hall?.contentView { closeHall() } }
  func closeHall() { hall?.close() }
  private func hallClosed() {
    (hall?.contentView as? WKWebView)?.evaluateJavaScript("window.close()")   // tells the page that its second window is gone
    notes.forEach(NotificationCenter.default.removeObserver); notes = []; awake.map(ProcessInfo.processInfo.endActivity); awake = nil; hall = nil
  }
  func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
    let o = NSOpenPanel(); o.allowsMultipleSelection = p.allowsMultipleSelection; o.directoryURL = folder; o.message = "Choose both files: Export Players and Export Player Results"
    o.beginSheetModal(for: self) { completionHandler($0 == .OK ? o.urls : nil) }
  }
  /// "print": a page in WebKit can't open the print window itself.
  func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
    guard m.frameInfo.isMainFrame, m.webView === web else { return }
    if let b = m.body as? [String: Any], let name = b["save"] as? String, let text = b["text"] as? String { return keep(name, text) }
    switch m.body as? String { case "serve": return serve(); case "unserve": door?.stop(); door = nil; return; case "print": break; default: return }
    printing().runModal(for: self, delegate: self, didRun: #selector(printed(_:ok:context:)), contextInfo: nil)
  }
  func printing() -> NSPrintOperation {
    let i = NSPrintInfo.shared.copy() as! NSPrintInfo; i.horizontalPagination = .fit
    let op = web.printOperation(with: i); op.jobTitle = "Arbiter tools"; op.view?.frame = NSRect(origin: .zero, size: i.paperSize)
    return op
  }
  /// The file for Swiss-Manager goes next to the exported files. It never replaces another file.
  private func keep(_ name: String, _ text: String) {
    let players = name.hasSuffix(".trf"), end = players ? "trf" : "xml", place = players ? folder : sent.last?.file.deletingLastPathComponent() ?? folder
    let base = (name as NSString).deletingPathExtension.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: ".")
    for n in 1...50 {
      let file = place.appendingPathComponent(n == 1 ? "\(base).\(end)" : "\(base) (\(n)).\(end)")
      if FileManager.default.fileExists(atPath: file.path) { continue }
      do { try Data(text.utf8).write(to: file, options: .withoutOverwriting); web.callAsyncJavaScript("savedFile(name)", arguments: ["name": file.lastPathComponent], in: nil, in: .page); return } catch { break }
    }
    web.evaluateJavaScript("savedFile('', 'The file could not be saved. Print the list and type the results in.')")
  }
  private func serve() {
    guard door == nil else { return }
    door = PhoneDoor(page: page.deletingLastPathComponent().appendingPathComponent("phone.html"), answer: { [weak self] r, done in
      guard let self = self, self.ready else { return done(503, "{}") }
      self.web.callAsyncJavaScript("return collectRequest(method, path, body, key)", arguments: ["method": r.method, "path": r.path, "body": r.body, "key": r.key], in: nil, in: .page) { v in
        guard case .success(let x) = v, let t = x as? String, let o = (try? JSONSerialization.jsonObject(with: Data(t.utf8))) as? [String: Any], let s = o["status"] as? Int,
              let body = try? JSONSerialization.data(withJSONObject: o["body"] ?? [:]) else { return done(503, "{}") }
        done(s, String(decoding: body, as: UTF8.self))
      }
    }, changed: { [weak self] a, why in self?.web.callAsyncJavaScript("serving(address, why)", arguments: ["address": a ?? "", "why": why ?? ""], in: nil, in: .page) })
    door?.start()
    if door == nil { web.evaluateJavaScript("serving('', 'A file is missing. Open Swiss-Manager Setup and click Repair.')") }
  }
  @objc private func printed(_ op: NSPrintOperation, ok: Bool, context: UnsafeMutableRawPointer?) { web.evaluateJavaScript("printed()") }
  override func close() { timer?.invalidate(); door?.stop(); door = nil; closeHall(); super.close() }

  /// Used by the self-test: waits for a piece of JavaScript to become true.
  func waits(_ js: String, in view: WKWebView? = nil, seconds: Double = 8) -> Bool {
    let end = Date(timeIntervalSinceNow: seconds); var yes = false
    while !yes, Date() < end { (view ?? web).evaluateJavaScript(js) { v, _ in yes = yes || (v as? Bool ?? false) }; RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
    return yes
  }
}
