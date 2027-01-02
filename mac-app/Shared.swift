// Parts used by both apps: Swiss-Manager Setup and Swiss-Manager (the starter).
// Part of Swiss-Manager for Mac, made by Amisu Abdulsemiu Omotoyosi. Licence: AGPL-3.0-or-later, see NOTICE.md.
import AppKit
import SwiftUI

enum Project {
  static let author = "Amisu Abdulsemiu Omotoyosi"
  static let page = "https://github.com/amisuabdul/swiss-manager-mac"
  static let site = "https://swiss-manager-mac.vercel.app"
  /// The address of the tip page. While it is empty, the app mentions tips nowhere.
  static let tip = "https://swiss-manager-mac.vercel.app/tip"
  static let versionsFile = "https://raw.githubusercontent.com/amisuabdul/swiss-manager-mac/main/versions.txt"
  static let appID = "io.github.amisuabdul.swiss-manager-mac"
  static var version: String { Bundle.main.object(forInfoDictionaryKey: "SMMVersion") as? String ?? "dev" }
}

enum Paths {
  static let home = FileManager.default.homeDirectoryForCurrentUser
  static let support = home.appendingPathComponent("Library/Application Support/SwissManagerMac")
  static let apps = ProcessInfo.processInfo.environment["SMM_APPS_DIR"] ?? "/Applications"   // changed only for tests
  static let prefix = support.appendingPathComponent("prefix")
  static let previous = support.appendingPathComponent("previous-version")
  static let wineBin = support.appendingPathComponent("Wine Stable.app/Contents/Resources/wine/bin")
  static let log = home.appendingPathComponent("Library/Logs/SwissManagerMac.log")
  static let data = home.appendingPathComponent("Swiss-Manager")
  static let printed = data.appendingPathComponent("Printed")
  /// The installed SwissManager.exe, or nil when Swiss-Manager is not set up.
  static var exe: URL? {
    guard let text = try? String(contentsOf: support.appendingPathComponent("exe-path"), encoding: .utf8) else { return nil }
    let path = text.trimmingCharacters(in: .newlines)
    return FileManager.default.fileExists(atPath: path) ? URL(fileURLWithPath: path) : nil
  }
}

// MARK: - Look

extension NSColor {
  convenience init(hex: Int) {
    self.init(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
  }
}
private func pair(_ light: Int, _ dark: Int) -> Color {
  Color(NSColor(name: nil) { look in
    NSColor(hex: look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
  })
}
enum Look {
  static let window = pair(0xFFFFFF, 0x1C2320), ink = pair(0x16201B, 0xEFF4F0), soft = pair(0x55625B, 0xA9B6AE)
  static let line = pair(0xD9E0DB, 0x3A4640), edge = pair(0xAEBBB2, 0x66766D), panel = pair(0xF1F5F2, 0x28322D)
  static let go = pair(0x1F5C42, 0x63C294), goInk = pair(0xFFFFFF, 0x0D1913)
  static let dark = pair(0x2E6A4E, 0x265A44), light = pair(0xE3EAE2, 0xBCCBC0), mark = pair(0xF3CF55, 0xE9C349)
  static let pieceInk = Color(NSColor(hex: 0x16201B))
}

/// Chess pieces, drawn on a 100 x 100 field.
enum Piece {
  case pawn, blackPawn, queen
  var parts: [CGPath] {
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil) }
    func pill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: 9), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil) }
    func base(_ x: CGFloat, _ w: CGFloat) -> CGPath {
      let p = CGMutablePath()
      p.move(to: CGPoint(x: x, y: 91)); p.addLine(to: CGPoint(x: x, y: 85))
      p.addQuadCurve(to: CGPoint(x: x + 6, y: 79), control: CGPoint(x: x, y: 79)); p.addLine(to: CGPoint(x: x + w - 6, y: 79))
      p.addQuadCurve(to: CGPoint(x: x + w, y: 85), control: CGPoint(x: x + w, y: 79)); p.addLine(to: CGPoint(x: x + w, y: 91))
      p.closeSubpath(); return p
    }
    let body = CGMutablePath()
    if self == .queen {
      let points = [(27, 71), (17, 35), (34, 54), (35, 26), (46, 51), (50, 22), (54, 51), (65, 26), (66, 54), (83, 35), (73, 71)]
      body.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) }); body.closeSubpath()
      return [body, circle(17, 31, 5), circle(35, 21, 5), circle(50, 16, 5), circle(65, 21, 5), circle(83, 31, 5), pill(23.5, 70, 53), base(21, 58)]
    }
    body.move(to: CGPoint(x: 42, y: 50)); body.addLine(to: CGPoint(x: 58, y: 50))
    body.addCurve(to: CGPoint(x: 70, y: 80), control1: CGPoint(x: 59, y: 63), control2: CGPoint(x: 63, y: 72))
    body.addLine(to: CGPoint(x: 30, y: 80))
    body.addCurve(to: CGPoint(x: 42, y: 50), control1: CGPoint(x: 37, y: 72), control2: CGPoint(x: 41, y: 63)); body.closeSubpath()
    return [body, base(22, 56), circle(50, 27, 15), pill(32.5, 42, 35)]
  }
  /// The pawn for the menu bar; macOS colours it.
  static var menuBarImage: NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
      guard let c = NSGraphicsContext.current?.cgContext else { return false }
      c.scaleBy(x: 0.18, y: 0.18); c.setFillColor(.black)
      for p in Piece.pawn.parts { c.addPath(p); c.fillPath() }
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Swiss-Manager menu"
    return image
  }
}
struct PieceView: View {
  let piece: Piece, size: CGFloat
  var body: some View {
    let black = piece == .blackPawn, scale = CGAffineTransform(scaleX: size / 100, y: size / 100)
    return ZStack {
      ForEach(0..<piece.parts.count, id: \.self) { i in
        Path(piece.parts[i]).applying(scale).fill(black ? Look.pieceInk : .white)
        Path(piece.parts[i]).applying(scale).stroke(black ? .white : Look.pieceInk, style: StrokeStyle(lineWidth: (black ? 4 : 4.5) * size / 100, lineJoin: .round))
      }
    }.frame(width: size, height: size)
  }
}

struct Title: View {
  let text: String, size: CGFloat
  init(_ text: String, size: CGFloat = 31) { self.text = text; self.size = size }
  var body: some View {
    // Non-breaking hyphens keep "Swiss-Manager" on one line.
    Text(text.replacingOccurrences(of: "Swiss-Manager", with: "Swiss\u{2011}Manager"))
      .font(.system(size: size, weight: .bold)).tracking(-size * 0.018).foregroundColor(Look.ink)
      .fixedSize(horizontal: false, vertical: true).accessibilityLabel(text).accessibilityAddTraits(.isHeader)
  }
}
struct Note: View {
  let text: String, size: CGFloat
  init(_ text: String, size: CGFloat = 15) { self.text = text; self.size = size }
  var body: some View {
    Text(text.replacingOccurrences(of: "Swiss-Manager", with: "Swiss\u{2011}Manager")).font(.system(size: size)).lineSpacing(size * 0.22).foregroundColor(Look.soft).fixedSize(horizontal: false, vertical: true)
  }
}
struct MainButton: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: 14.5, weight: .semibold)).padding(.horizontal, 20).frame(height: 40).foregroundColor(Look.goInk)
      .background(RoundedRectangle(cornerRadius: 10).fill(Look.go)).opacity(c.isPressed ? 0.8 : 1).contentShape(Rectangle())
  }
}
struct QuietButton: ButtonStyle {
  var width: CGFloat? = nil
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: 14.5, weight: .medium)).padding(.horizontal, 18).frame(width: width, height: 40).foregroundColor(Look.ink)
      .background(RoundedRectangle(cornerRadius: 10).strokeBorder(Look.edge)).opacity(c.isPressed ? 0.6 : 1).contentShape(Rectangle())
  }
}
/// The wide buttons with a word in bold and a short explanation.
struct ChoiceButton: ButtonStyle {
  let main: Bool
  func makeBody(configuration c: Configuration) -> some View {
    c.label.padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
      .foregroundColor(main ? Look.goInk : Look.ink)
      .background(RoundedRectangle(cornerRadius: 10).fill(main ? Look.go : Look.panel)).opacity(c.isPressed ? 0.8 : 1).contentShape(Rectangle())
  }
}

/// A SwiftUI view in a plain box, so that it cannot make the window taller by the
/// height of the title bar.
func box<V: View>(_ view: V, _ width: CGFloat, _ height: CGFloat) -> NSView {
  let size = NSRect(x: 0, y: 0, width: width, height: height), outer = NSView(frame: size)
  let inner = NSHostingView(rootView: view.frame(width: width, height: height).background(Look.window).edgesIgnoringSafeArea(.all))
  inner.frame = size
  inner.autoresizingMask = [.width, .height]
  outer.addSubview(inner)
  return outer
}

/// A window whose content runs under the red, yellow and green buttons.
func makeWindow<V: View>(_ title: String, width: CGFloat = 760, height: CGFloat = 520, _ view: V) -> NSWindow {
  let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                        styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
  window.title = title
  window.titleVisibility = .hidden
  window.titlebarAppearsTransparent = true
  window.isMovableByWindowBackground = true
  window.isReleasedWhenClosed = false
  window.contentView = box(view, width, height)
  window.setContentSize(NSSize(width: width, height: height))
  window.center()
  return window
}

@discardableResult
func alert(_ title: String, _ text: String = "", _ buttons: [String] = ["OK"]) -> Int {
  let a = NSAlert()
  a.messageText = title; a.informativeText = text
  buttons.forEach { a.addButton(withTitle: $0) }
  NSApp.activate(ignoringOtherApps: true)
  return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
}

/// Draws a view into a PNG file. Used to check every screen without clicking.
func snapshot<V: View>(_ view: V, width: CGFloat = 760, height: CGFloat = 520, dark: Bool, to file: URL) {
  let window = makeWindow("", width: width, height: height, view)
  window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
  guard let content = window.contentView else { return }
  content.layoutSubtreeIfNeeded()
  RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.15))
  guard let rep = content.bitmapImageRepForCachingDisplay(in: content.bounds) else { return }
  content.cacheDisplay(in: content.bounds, to: rep)
  try? rep.representation(using: .png, properties: [:])?.write(to: file)
}

// MARK: - Versions

/// Reads the version number stored inside a Windows program.
func programVersion(_ file: URL) -> String? {
  guard let data = try? Data(contentsOf: file, options: .mappedIfSafe),
        let r = data.range(of: Data([0xBD, 0x04, 0xEF, 0xFE, 0, 0, 1, 0])), r.upperBound + 8 <= data.count else { return nil }
  let b = [UInt8](data[r.upperBound..<r.upperBound + 8])
  func n(_ i: Int) -> Int { Int(b[i]) + Int(b[i + 1]) * 256 }
  return "\(n(2)).\(n(0)).\(n(6)).\(n(4))"
}
func isNewer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }

struct Versions {
  var setup = "", tested: [String] = []
  /// versions.txt has lines such as "setup 1.0.0" and "swiss-manager 15.0.0.17 SHA-256".
  init(_ text: String) {
    for line in text.split(separator: "\n") where !line.hasPrefix("#") {
      let words = line.split(separator: " ").map(String.init)
      if words.count >= 2, words[0] == "setup" { setup = words[1] }
      if words.count >= 2, words[0] == "swiss-manager" { tested.append(words[1]) }
    }
  }
  static var builtIn: Versions {
    let file = Bundle.main.url(forResource: "versions", withExtension: "txt")
    return Versions(file.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
  }
  /// The newest list from the project page; nil when it cannot be reached.
  static func latest(_ done: @escaping (Versions?) -> Void) {
    var request = URLRequest(url: URL(string: Project.versionsFile)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
    request.setValue("swiss-manager-mac", forHTTPHeaderField: "User-Agent")
    URLSession.shared.dataTask(with: request) { data, response, _ in
      let ok = (response as? HTTPURLResponse)?.statusCode == 200
      let list = ok ? data.flatMap { String(data: $0, encoding: .utf8) }.map(Versions.init) : nil
      DispatchQueue.main.async { done(list?.setup.isEmpty == false ? list : nil) }
    }.resume()
  }
}

// MARK: - Log and problem reports

func run(_ tool: String, _ arguments: [String], environment: [String: String]? = nil, seconds: Double = 30) -> (code: Int32, text: String) {
  let p = Process(), pipe = Pipe()
  p.executableURL = URL(fileURLWithPath: tool); p.arguments = arguments
  if let environment = environment { p.environment = environment }
  p.standardOutput = pipe; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
  do { try p.run() } catch { return (-1, "") }
  let stop = DispatchWorkItem { if p.isRunning { p.terminate() } }
  DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: stop)
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  p.waitUntilExit(); stop.cancel()
  return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}
func sysctl(_ name: String) -> String {
  var size = 0
  guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 1 else { return "" }
  var bytes = [UInt8](repeating: 0, count: size)
  sysctlbyname(name, &bytes, &size, nil, 0)
  return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
}
var macDescription: String {
  let v = ProcessInfo.processInfo.operatingSystemVersion
  return "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion), \(sysctl("machdep.cpu.brand_string")), \(sysctl("hw.model"))"
}
/// Takes the user's account name out of text that may be sent to others.
func withoutUserName(_ text: String) -> String {
  let me = NSUserName()
  var t = text.replacingOccurrences(of: Paths.home.path, with: "~")
  for slash in ["/", "\\", "\\\\"] {
    t = t.replacingOccurrences(of: "users\(slash)\(me)", with: "users\(slash)~", options: .caseInsensitive)
  }
  return t
}

enum Report {
  /// Makes a zip with the log and versions, shows it in Finder and opens the
  /// report page of the website. Nothing is sent by itself.
  static func start() {
    let choice = alert("Report a problem",
      "This makes a file that says which Mac you have and what the program did. Your account name and your tournaments are not in it.\n\nA folder then opens with the file, and a web page shows how to send it. Nothing is sent until you send it yourself.",
      ["Continue", "Cancel"])
    guard choice == 0 else { return }
    guard let zip = makeZip() else { alert("The report could not be made", "The log is in Library/Logs/SwissManagerMac.log."); return }
    NSWorkspace.shared.activateFileViewerSelecting([zip])
    NSWorkspace.shared.open(URL(string: Project.site + "/report")!)   // the page says how, so it can change without a new app
  }
  static var swissVersion: String { Paths.exe.flatMap(programVersion) ?? "not installed" }
  static func makeZip() -> URL? {
    let fm = FileManager.default, stamp = DateFormatter()
    stamp.locale = Locale(identifier: "en_US_POSIX"); stamp.dateFormat = "yyyy-MM-dd HH.mm.ss"
    let name = "Problem report \(stamp.string(from: Date()))"
    let folder = fm.temporaryDirectory.appendingPathComponent("smm-\(UUID().uuidString)")
    let inner = folder.appendingPathComponent(name), out = Paths.data.appendingPathComponent("Problem reports/\(name).zip")
    defer { try? fm.removeItem(at: folder) }
    do {
      try fm.createDirectory(at: inner, withIntermediateDirectories: true)
      try fm.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
      let wine = (try? String(contentsOf: Paths.support.appendingPathComponent("wine-version"), encoding: .utf8)) ?? "unknown"
      let facts = "Swiss-Manager for Mac: \(Project.version)\nSwiss-Manager: \(swissVersion)\nWine: \(wine.split(separator: " ").first ?? "")\n\(macDescription)\n"
      try facts.write(to: inner.appendingPathComponent("Versions.txt"), atomically: true, encoding: .utf8)
      for file in [Paths.log, URL(fileURLWithPath: Paths.log.path + ".old")] {
        guard let data = try? Data(contentsOf: file) else { continue }
        let text = withoutUserName(String(decoding: data, as: UTF8.self))
        try text.write(to: inner.appendingPathComponent(file.lastPathComponent), atomically: true, encoding: .utf8)
      }
    } catch { return nil }
    return run("/usr/bin/ditto", ["-c", "-k", "--norsrc", "--noextattr", "--keepParent", inner.path, out.path]).code == 0 ? out : nil
  }
}

func showAbout() {
  let text = NSMutableAttributedString(string: "Made by \(Project.author)\nOpen source. Swiss-Manager itself is by Heinz Herzog. He has agreed to this Mac version, but he doesn't make it or support it, so it's unofficial.\n",
                                       attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor])
  text.append(NSAttributedString(string: "Website", attributes: [.link: URL(string: Project.site)!, .font: NSFont.systemFont(ofSize: 11)]))
  text.append(NSAttributedString(string: "   ", attributes: [.font: NSFont.systemFont(ofSize: 11)]))
  text.append(NSAttributedString(string: "Licence and source code", attributes: [.link: URL(string: Project.page + "/blob/main/NOTICE.md")!, .font: NSFont.systemFont(ofSize: 11)]))
  text.append(NSAttributedString(string: "\nFree software under the GNU AGPL, without warranty.", attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor]))
  NSApp.activate(ignoringOtherApps: true)
  NSApp.orderFrontStandardAboutPanel(options: [.applicationName: "Swiss-Manager for Mac", .applicationVersion: Project.version, .version: "", .credits: text])
}

/// The menu at the top of the screen that every Mac app needs for Cmd+Q and Cmd+C.
func standardMenu(_ name: String) -> NSMenu {
  let bar = NSMenu(), app = NSMenu(), edit = NSMenu(title: "Edit"), window = NSMenu(title: "Window")
  let about = NSMenuItem(title: "About \(name)", action: #selector(MenuActions.about), keyEquivalent: ""); about.target = MenuActions.shared
  let report = NSMenuItem(title: "Report a Problem...", action: #selector(MenuActions.report), keyEquivalent: ""); report.target = MenuActions.shared
  app.items = [about, report, .separator(), NSMenuItem(title: "Hide \(name)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"),
               NSMenuItem(title: "Quit \(name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")]
  edit.items = [NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")]
  window.items = [NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"),
                  NSMenuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")]
  for m in [app, edit, window] { let item = NSMenuItem(); item.submenu = m; bar.addItem(item) }
  return bar
}
final class MenuActions: NSObject {
  static let shared = MenuActions()
  @objc func about() { showAbout() }
  @objc func report() { Report.start() }
}
