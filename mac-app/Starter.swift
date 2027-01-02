// Swiss-Manager.app: starts Swiss-Manager in Wine and stays until it closes.
// Adds a pawn to the menu bar, with help for printing, copies and checks.
// Part of Swiss-Manager for Mac, made by Amisu Abdulsemiu Omotoyosi. Licence: AGPL-3.0-or-later, see NOTICE.md.
import AppKit
import PDFKit
import WebKit
import SwiftUI

let tournamentTypes = ["tunx", "turx", "tumx", "tutx"]
let clock: DateFormatter = { let f = DateFormatter(); f.dateStyle = .none; f.timeStyle = .short; return f }()
func when(_ d: Date) -> String {
  let day = DateFormatter(); day.doesRelativeDateFormatting = true; day.dateStyle = .medium; day.timeStyle = .none
  return day.string(from: d) + ", " + clock.string(from: d)
}
func modified(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast }
/// A file name that is not taken yet: "Name", "Name 2", "Name 3".
func freeName(_ folder: URL, _ name: String, _ type: String) -> URL {
  var url = folder.appendingPathComponent("\(name).\(type)"), n = 2
  while FileManager.default.fileExists(atPath: url.path) { url = folder.appendingPathComponent("\(name) \(n).\(type)"); n += 1 }
  return url
}

// MARK: - Wine

enum Wine {
  static func environment(_ extra: [String: String] = [:]) -> [String: String] {
    var e = ProcessInfo.processInfo.environment
    e["WINEPREFIX"] = Paths.prefix.path
    // Only real errors go to the log, so that a crash can be diagnosed.
    e["WINEDEBUG"] = "err+all,warn+seh,fixme-all"; e["MVK_CONFIG_LOG_LEVEL"] = "0"; e["WINEDLLOVERRIDES"] = "winemenubuilder.exe=d"
    return e.merging(extra) { $1 }
  }
  @discardableResult static func quick(_ arguments: [String]) -> String {
    run(Paths.wineBin.appendingPathComponent("wine").path, arguments, environment: environment(["WINEDEBUG": "-all"]), seconds: 40).text
  }
  static func setNumber(_ key: String, _ name: String, _ value: Int) { quick(["reg", "add", key, "/v", name, "/t", "REG_DWORD", "/d", String(value), "/f"]) }
  static func number(_ key: String, _ name: String) -> Int? {
    let text = quick(["reg", "query", key, "/v", name])
    return text.range(of: "0x[0-9a-f]+", options: .regularExpression).flatMap { Int(text[$0].dropFirst(2), radix: 16) }
  }
  static let settings = "HKCU\\Software\\SwissManager", desktop = "HKCU\\Control Panel\\Desktop"
  static func windowsPath(_ u: URL) -> String { "Z:" + u.path.replacingOccurrences(of: "/", with: "\\") }
}

// MARK: - Tournament files

struct Copy: Identifiable {
  let file: URL, date: Date, round: Int?
  var id: String { file.path }
  var label: String { round.map { "Round \($0) paired" } ?? "Saved" }
}
struct Tournament: Identifiable {
  let file: URL, copies: [Copy]
  var id: String { file.path }
  var name: String { file.deletingPathExtension().lastPathComponent }
}
enum Files {
  static func all(in folder: URL) -> [URL] {
    let e = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])
    return (e?.allObjects as? [URL] ?? []).prefix(20000).map { $0 }
  }
  /// Swiss-Manager keeps a copy next to the tournament at every save
  /// ("Name003.bak") and every pairing ("Name.TUNx_round_3.bak").
  static func tournaments(in folder: URL = Paths.data) -> [Tournament] {
    let files = all(in: folder), backups = files.filter { $0.pathExtension.lowercased() == "bak" }
    return files.filter { tournamentTypes.contains($0.pathExtension.lowercased()) }.map { file in
      let base = file.deletingPathExtension().lastPathComponent, full = file.lastPathComponent
      let copies: [Copy] = backups.compactMap { b in
        guard b.deletingLastPathComponent() == file.deletingLastPathComponent() else { return nil }
        let n = b.deletingPathExtension().lastPathComponent
        for start in [full, base] where n.lowercased().hasPrefix(start.lowercased()) {
          let rest = n.dropFirst(start.count)
          if rest.count == 3, rest.allSatisfy(\.isNumber) { return Copy(file: b, date: modified(b), round: nil) }
          if rest.lowercased().hasPrefix("_round_"), let r = Int(rest.dropFirst(7)) { return Copy(file: b, date: modified(b), round: r) }
        }
        return nil
      }
      return Tournament(file: file, copies: copies.sorted { $0.date > $1.date })
    }.sorted { modified($0.file) > modified($1.file) }
  }
  /// Copies an earlier copy to a new tournament file. Never replaces a file.
  static func restore(_ copy: Copy, of t: Tournament) throws -> URL {
    let time = DateFormatter(); time.dateFormat = "HH.mm"
    let name = "\(t.name) (\(copy.round.map { "round \($0)" } ?? time.string(from: copy.date)))"
    let target = freeName(t.file.deletingLastPathComponent(), name, t.file.pathExtension)
    try FileManager.default.copyItem(at: copy.file, to: target)
    return target
  }
  /// Wine's save window turns "List.xls" into "List.xls..xls".
  static func fixExcelNames(in folder: URL = Paths.data) {
    for file in all(in: folder) where file.lastPathComponent.lowercased().hasSuffix(".xls..xls") && modified(file).timeIntervalSinceNow < -3 {
      let good = file.deletingLastPathComponent().appendingPathComponent(String(file.lastPathComponent.dropLast(5)))
      if !FileManager.default.fileExists(atPath: good.path) { try? FileManager.default.moveItem(at: file, to: good) }
    }
  }
}

/// A second copy of every changed tournament on a USB stick or in iCloud Drive.
enum SecondCopy {
  static let key = "SecondCopyFolder"
  static var folder: URL? {
    get { UserDefaults.standard.string(forKey: key).map { URL(fileURLWithPath: $0) } }
    set { UserDefaults.standard.set(newValue?.path, forKey: key) }
  }
  static var iCloud: URL? {
    let u = Paths.home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
    return FileManager.default.fileExists(atPath: u.path) ? u : nil
  }
  static var place: String {
    guard let f = folder else { return "" }
    if let i = iCloud, f.path.hasPrefix(i.path) { return "in iCloud Drive" }
    let parts = f.pathComponents
    return parts.count > 2 && parts[1] == "Volumes" ? "on \(parts[2])" : "in \(f.lastPathComponent)"
  }
  static func update(from source: URL = Paths.data, to chosen: URL? = nil, keep: Int = 20) {
    let fm = FileManager.default
    guard let target = chosen ?? folder, fm.fileExists(atPath: target.path) else { return }   // the stick is not plugged in
    let stamp = DateFormatter(); stamp.locale = Locale(identifier: "en_US_POSIX"); stamp.dateFormat = "yyyy-MM-dd HH.mm.ss"
    for t in Files.tournaments(in: source) where modified(t.file).timeIntervalSinceNow < -5 {
      let folder = target.appendingPathComponent("Swiss-Manager copies/\(t.name)")
      let copy = folder.appendingPathComponent("\(t.name) \(stamp.string(from: modified(t.file))).\(t.file.pathExtension)")
      if fm.fileExists(atPath: copy.path) { continue }
      try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
      let part = folder.appendingPathComponent(".copying")
      try? fm.removeItem(at: part)
      guard (try? fm.copyItem(at: t.file, to: part)) != nil, fm.contentsEqual(atPath: t.file.path, andPath: part.path),
            (try? fm.moveItem(at: part, to: copy)) != nil else { try? fm.removeItem(at: part); continue }
      // Names start with the date, so the oldest come first. Only our own copies are here.
      let ours = ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasPrefix(t.name + " ") && $0.lowercased().hasSuffix("." + t.file.pathExtension.lowercased()) }.sorted()
      for old in ours.dropLast(keep) { try? fm.removeItem(at: folder.appendingPathComponent(old)) }
    }
  }
  static var newest: Date? {
    guard let f = folder else { return nil }
    return Files.all(in: f.appendingPathComponent("Swiss-Manager copies")).filter { tournamentTypes.contains($0.pathExtension.lowercased()) }.map(modified).max()
  }
}

// MARK: - Small panel while Swiss-Manager opens

struct OpeningView: View {
  var body: some View {
    HStack(spacing: 0) {
      ZStack(alignment: .topLeading) {
        ForEach(0..<9, id: \.self) { i in
          Rectangle().fill(i % 2 == 0 ? Look.dark : Look.light).frame(width: 55, height: 55).offset(x: CGFloat(i % 3) * 55, y: CGFloat(i / 3) * 55)
        }
        ZStack { Look.mark; PieceView(piece: .queen, size: 49) }.frame(width: 55, height: 55).offset(x: 55)
      }.frame(width: 165, height: 165, alignment: .topLeading).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 8) {
        Title("Opening Swiss-Manager", size: 21)
        Note("This takes a few seconds. The first time takes longer.", size: 14.5)
      }.padding(.leading, 28).padding(.trailing, 20)
      Spacer(minLength: 0)
    }.frame(width: 440, height: 165)
  }
}

// MARK: - After Print

final class PrintModel: ObservableObject {
  @Published var file: URL
  @Published var page = 0
  @Published var copied = 0   // how many pictures are on the clipboard, 0: none from this window
  @Published var large = false
  @Published var trouble = ""
  @Published var printer: String?
  let document: PDFDocument?
  weak var window: NSWindow?
  init(_ file: URL, printer: String? = nil) { self.file = file; self.printer = printer; document = PDFDocument(url: file) }
  var printNote: String { printer.map { "On paper, with \($0)" } ?? "No printer is set up on this Mac yet" }
  var pages: Int { document?.pageCount ?? 1 }
  var image: NSImage { document?.page(at: page)?.thumbnail(of: large ? NSSize(width: 1900, height: 2052) : NSSize(width: 1000, height: 1080), for: .mediaBox) ?? NSImage() }
  var name: String { Self.name(file) }
  /// "Pairings round 1 2026-12-31 19.13.35" without the date
  static func name(_ file: URL) -> String {
    file.deletingPathExtension().lastPathComponent.replacingOccurrences(of: " \\d{4}-\\d\\d-\\d\\d \\d\\d\\.\\d\\d\\.\\d\\d( \\(\\d+\\))?$", with: "", options: .regularExpression)
  }
  func turn(_ by: Int) {
    page = min(max(0, page + by), pages - 1); trouble = ""; if copied == 1 { copied = 0 }
  }
  func print() {
    guard let op = document.flatMap({ Self.operation($0, title: name) }) else { return }
    if let w = window { op.runModal(for: w, delegate: nil, didRun: nil, contextInfo: nil) } else { op.run() }
  }
  /// Prints on the paper this Mac uses, A4 or US Letter, and makes the page fit.
  static func operation(_ document: PDFDocument, title: String, info: NSPrintInfo = .shared) -> NSPrintOperation? {
    let info = info.copy() as! NSPrintInfo
    info.topMargin = 0; info.bottomMargin = 0; info.leftMargin = 0; info.rightMargin = 0
    let op = document.printOperation(for: info, scalingMode: .pageScaleToFit, autoRotate: true)
    op?.jobTitle = title
    op?.printPanel.options.formUnion([.showsCopies, .showsPageRange, .showsPaperSize, .showsPreview])
    return op
  }
  /// A page to try the printer in the hall with. The frame shows if an edge is cut off.
  static func testPage(_ size: NSSize = NSPrintInfo.shared.paperSize) -> PDFDocument {
    let image = NSImage(size: size, flipped: true) { b in
      NSColor.white.setFill(); b.fill(); NSColor.black.set()
      let frame = NSBezierPath(rect: b.insetBy(dx: 28, dy: 28)); frame.lineWidth = 1.5; frame.stroke()
      func text(_ t: String, _ y: CGFloat, _ s: CGFloat, _ w: NSFont.Weight = .regular) { (t as NSString).draw(in: NSRect(x: 60, y: y, width: b.width - 120, height: 90), withAttributes: [.font: NSFont.systemFont(ofSize: s, weight: w), .foregroundColor: NSColor.black]) }
      text("The printer works", 70, 30, .bold)
      text("You should see a complete frame around this page. If a side is missing, choose another paper size in the print window.", 120, 13)
      text("Names: Müller, Łukasz, Đorđević, Иванова, Παπαδόπουλος, Adébáyọ̀", 180, 13)
      for i in 0..<64 where (i / 8 + i % 8) % 2 == 1 { NSRect(x: 60 + CGFloat(i % 8) * 36, y: 230 + CGFloat(i / 8) * 36, width: 36, height: 36).fill() }
      NSBezierPath(rect: NSRect(x: 60, y: 230, width: 288, height: 288)).stroke()
      return true
    }
    let pdf = PDFDocument(); if let page = PDFPage(image: image) { pdf.insert(page, at: 0) }
    return pdf
  }
  /// One page as picture data, several as picture files, which WhatsApp takes as one message with several pictures.
  func copyPictures(all: Bool, to board: NSPasteboard = .general) {
    trouble = ""
    let wanted = all && pages > 1 ? Array(0..<pages) : [page]
    if wanted.count == 1 {
      guard let p = document?.page(at: page), let png = picture(of: p) else { trouble = "The picture could not be made. Share the PDF instead."; return }
      board.clearContents(); board.setData(png, forType: .png); copied = 1; return
    }
    guard let files = pictureFiles(wanted) else { trouble = "The pictures could not be made. Share the PDF instead."; return }
    board.clearContents(); board.writeObjects(files as [NSURL]); copied = files.count
  }
  /// Numbered, so that they stay in order. All pages or none: a missing page would leave players out.
  func pictureFiles(_ wanted: [Int]) -> [URL]? {
    let fm = FileManager.default, root = fm.temporaryDirectory.appendingPathComponent("Swiss-Manager pictures"), folder = root.appendingPathComponent(UUID().uuidString)
    // Yesterday's pictures are not needed any more. Today's may still be on the clipboard.
    for old in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where modified(old) < Date(timeIntervalSinceNow: -86400) { try? fm.removeItem(at: old) }
    guard (try? fm.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return nil }
    var files: [URL] = []
    for n in wanted {
      let f = folder.appendingPathComponent(String(format: "%@ %02d.png", name, n + 1))
      guard let p = document?.page(at: n), let png = autoreleasepool(invoking: { picture(of: p, scale: 2.5) }), (try? png.write(to: f)) != nil else { return nil }
      files.append(f)
    }
    return files
  }
}
/// A page as a PNG picture without its white margins.
func picture(of page: PDFPage, scale: CGFloat = 3) -> Data? {
  let box = page.bounds(for: .mediaBox), w = Int(box.width * scale), h = Int(box.height * scale)
  guard w > 0, h > 0, let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
  c.setFillColor(.white); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
  c.scaleBy(x: scale, y: scale); page.draw(with: .mediaBox, to: c)
  guard let image = c.makeImage(), let raw = c.data else { return nil }
  let px = raw.bindMemory(to: UInt8.self, capacity: w * h * 4)
  var left = w, right = -1, top = h, bottom = -1
  for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4] < 245 || px[(y * w + x) * 4 + 1] < 245 || px[(y * w + x) * 4 + 2] < 245 {
    left = min(left, x); right = max(right, x); top = min(top, y); bottom = max(bottom, y)
  } }
  guard right >= left else { return nil }
  let edge = Int(12 * scale)
  let part = CGRect(x: left - edge, y: top - edge, width: right - left + 2 * edge, height: bottom - top + 2 * edge).intersection(CGRect(x: 0, y: 0, width: w, height: h))
  return image.cropping(to: part).flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
}
struct PrintView: View {
  static let size = NSSize(width: 980, height: 660)
  @ObservedObject var m: PrintModel
  var share: () -> Void = {}
  func row(_ icon: String, _ a: String, _ b: String, main: Bool = false, _ go: @escaping () -> Void) -> some View {
    Button(action: go) {
      HStack(spacing: 14) {
        Image(systemName: icon).font(.system(size: 19, weight: .medium)).frame(width: 26).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) { Text(a).font(.system(size: 15, weight: .semibold)); Text(b).font(.system(size: 13.5)).lineLimit(1).truncationMode(.middle) }
      }
    }.buttonStyle(ChoiceButton(main: main))
  }
  func arrow(_ icon: String, _ name: String, _ by: Int, _ off: Bool) -> some View {
    Button { m.turn(by) } label: { Image(systemName: icon).font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 32).contentShape(Rectangle()) }
      .keyboardShortcut(by < 0 ? .leftArrow : .rightArrow, modifiers: []).disabled(off).opacity(off ? 0.35 : 1).accessibilityLabel(name)
  }
  var paper: some View {
    let shape = m.document?.page(at: m.page).map { p -> CGFloat in let b = p.bounds(for: .mediaBox); return p.rotation % 180 == 0 ? b.width / max(b.height, 1) : b.height / max(b.width, 1) } ?? 0.707
    let fit = NSSize(width: min(500, 540 * shape), height: min(540, 500 / shape))
    return ScrollView(m.large ? [.horizontal, .vertical] : []) {
      Image(nsImage: m.image).resizable().interpolation(.high).frame(width: fit.width * (m.large ? 1.9 : 1), height: fit.height * (m.large ? 1.9 : 1)).background(Color.white)
        .onTapGesture { m.large.toggle() }.accessibilityLabel("Preview of page \(m.page + 1)")
    }.frame(width: m.large ? 500 : fit.width, height: m.large ? 540 : fit.height).shadow(color: .black.opacity(0.25), radius: 10, y: 3)
  }
  var body: some View {
    HStack(spacing: 0) {
      VStack(spacing: 0) {
        Spacer(minLength: 0); paper; Spacer(minLength: 0)
        HStack(spacing: 8) {
          if m.pages > 1 { arrow("chevron.left", "Page before", -1, m.page == 0) }
          Text("Page \(m.page + 1) of \(m.pages)").font(.system(size: 13.5)).monospacedDigit()
          if m.pages > 1 { arrow("chevron.right", "Next page", 1, m.page >= m.pages - 1) }
          Button { m.large.toggle() } label: { Image(systemName: m.large ? "minus.magnifyingglass" : "plus.magnifyingglass").font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 32).contentShape(Rectangle()) }
            .accessibilityLabel(m.large ? "Show the whole page" : "Make it bigger").help(m.large ? "Show the whole page" : "Make it bigger")
        }.buttonStyle(PlainButtonStyle()).foregroundColor(.white).frame(height: 32)
      }.padding(.top, 32).padding(.bottom, 16).frame(width: 560, height: Self.size.height).background(Look.dark)
      VStack(alignment: .leading, spacing: 0) {
        Title("Your list is ready", size: 29)
        Text(m.name).font(.system(size: 15)).foregroundColor(Look.soft).lineLimit(2).padding(.top, 12)
        VStack(spacing: 10) {
          row("printer", "Print", m.printNote, main: true) { m.print() }.keyboardShortcut(.defaultAction)
          if m.pages > 1 {
            row(m.copied > 1 ? "checkmark" : "photo.on.rectangle", m.copied > 1 ? "\(m.copied) pictures copied" : "Copy all \(m.pages) pages", m.copied > 1 ? "Now paste them into the chat" : "As pictures, for a WhatsApp group") { m.copyPictures(all: true) }
          }
          row(m.copied == 1 ? "checkmark" : "photo", m.copied == 1 ? "Picture copied" : m.pages > 1 ? "Copy only page \(m.page + 1)" : "Copy as picture", m.copied == 1 ? "Now paste it into the chat" : m.pages > 1 ? "As one picture" : "For a WhatsApp group") { m.copyPictures(all: false) }
          row("square.and.arrow.up", "Share the PDF", "By AirDrop, Mail or Messages", share)
        }.padding(.top, 24)
        if !m.trouble.isEmpty { Note(m.trouble, size: 13.5).padding(.top, 14) }
        Spacer()
        HStack {
          Note("Saved in your Printed folder", size: 13); Spacer()
          Button("Open PDF") { NSWorkspace.shared.open([m.file], withApplicationAt: URL(fileURLWithPath: "/System/Applications/Preview.app"), configuration: NSWorkspace.OpenConfiguration()) }.buttonStyle(QuietButton()).fixedSize()
        }
      }.padding(EdgeInsets(top: 54, leading: 36, bottom: 26, trailing: 36)).frame(width: 420, height: Self.size.height, alignment: .topLeading)
    }
  }
}

// MARK: - Big screen for the hall

/// What the players see: the list, and a clock that counts down to the round.
final class HallModel: ObservableObject {
  @Published var file: URL? { didSet { load() } }
  @Published var pictures: [NSImage] = []
  @Published var page = 0
  @Published var round = max(1, UserDefaults.standard.integer(forKey: "RoundNumber"))
  @Published var start: Date?
  @Published var late = UserDefaults.standard.integer(forKey: "DefaultTime")   // minutes after the start, 0: not shown
  @Published var now = Date()
  @Published var showing = false
  let files: [URL]
  private var timer: Timer?, ticks = 0
  init(_ files: [URL], chosen: URL? = nil) { self.files = files; file = chosen ?? files.first; load() }
  private func load() {
    page = 0; ticks = 0
    guard let file = file, let pdf = PDFDocument(url: file) else { pictures = []; return }
    pictures = (0..<min(pdf.pageCount, 40)).compactMap { pdf.page(at: $0).flatMap { picture(of: $0) }.flatMap(NSImage.init(data:)) }   // without white margins
  }
  /// Tall pages stand side by side, so that the letters are bigger.
  var side: Int { pictures.count > 1 && pictures.allSatisfy { $0.size.height > $0.size.width * 1.1 } ? 2 : 1 }
  var shown: [NSImage] { Array(pictures.dropFirst(page).prefix(side)) }
  func run() {
    timer?.invalidate(); ticks = 0
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      guard let self = self else { return }
      self.now = Date(); self.ticks += 1
      if self.ticks % 15 == 0, self.pictures.count > self.side { self.page = self.page + self.side < self.pictures.count ? self.page + self.side : 0 }
    }
  }
  func stop() { timer?.invalidate(); timer = nil }
  func begin(in minutes: Double) { start = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 60).rounded(.up) * 60 + minutes * 60) }
  /// The words next to the list. "last": the final minute.
  static func words(round: Int, start: Date?, late: Int, now: Date) -> (head: String, big: String, small: String, last: Bool) {
    guard let start = start else { return ("Round", "\(round)", "", false) }
    let left = Int(start.timeIntervalSince(now).rounded(.up)), limit = late > 0 ? "Default time \(clock.string(from: start.addingTimeInterval(Double(late) * 60)))" : ""
    if left <= 0 { return ("Round \(round)", "Started", "at \(clock.string(from: start))" + (limit.isEmpty ? "" : "\n" + limit), false) }
    let time = left >= 3600 ? String(format: "%d:%02d:%02d", left / 3600, left / 60 % 60, left % 60) : String(format: "%d:%02d", left / 60, left % 60)
    return ("Round \(round) starts in", time, "at \(clock.string(from: start))" + (limit.isEmpty ? "" : "\n" + limit), left <= 60)
  }
}
/// Drawn for 1280 x 720 and made bigger or smaller to fit any screen.
struct HallView: View {
  @ObservedObject var m: HallModel
  var body: some View {
    GeometryReader { g in
      let k = min(g.size.width / 1280, g.size.height / 720), w = HallModel.words(round: m.round, start: m.start, late: m.late, now: m.now), side: CGFloat = 340 * k
      HStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 0) {
          Text(w.head).font(.system(size: 30 * k, weight: .semibold))
          Text(w.big).font(.system(size: (w.big.count > 5 ? 74 : 104) * k, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundColor(w.last ? Look.mark : .white)
          Text(w.small).font(.system(size: 26 * k)).lineSpacing(6 * k).opacity(0.85)
          Spacer()
          Text(clock.string(from: m.now)).font(.system(size: 46 * k, weight: .semibold)).monospacedDigit()
          if m.pictures.count > m.side { Text("Page \(m.page + 1)\(m.shown.count > 1 ? " and \(m.page + 2)" : "") of \(m.pictures.count)").font(.system(size: 20 * k)).opacity(0.85).padding(.top, 4 * k) }
        }.foregroundColor(.white).padding(32 * k).frame(width: side, height: g.size.height, alignment: .leading)
        ZStack {
          Color.white
          if m.shown.isEmpty { PieceView(piece: .queen, size: 220 * k) }
          HStack(alignment: .top, spacing: 28 * k) {
            ForEach(0..<m.shown.count, id: \.self) { i in Image(nsImage: m.shown[i]).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
          }.padding(18 * k)
        }.frame(width: g.size.width - side, height: g.size.height)
      }.background(Color(NSColor(hex: 0x1F5C42)))
    }.accessibilityElement(children: .ignore).accessibilityLabel("The screen in the hall")
  }
}
final class BigScreen: NSWindow {
  let model: HallModel
  private var awake: NSObjectProtocol?, cable: NSObjectProtocol?
  init(_ m: HallModel, on screen: NSScreen) {
    model = m
    super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
    isReleasedWhenClosed = false; level = .statusBar; backgroundColor = NSColor(hex: 0x1F5C42); collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
    contentView = NSHostingView(rootView: HallView(m: m)); setFrame(screen.frame, display: true)
    awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Showing the list in the hall")
    m.showing = true
    // Without this, macOS would move the picture onto the arbiter's own screen.
    let count = NSScreen.screens.count
    cable = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
      if NSScreen.screens.count < count { self?.close() } else if let s = self?.screen { self?.setFrame(s.frame, display: true) }
    }
  }
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { close() }   // Esc
  override func mouseDown(with event: NSEvent) { if NSScreen.screens.count == 1 { close() } }
  override func close() { awake.map(ProcessInfo.processInfo.endActivity); awake = nil; cable.map(NotificationCenter.default.removeObserver); cable = nil; model.showing = false; super.close() }
}
struct HallControl: View {
  @ObservedObject var m: HallModel
  var screens = NSScreen.screens.count
  var toggle: () -> Void = {}
  func label(_ t: String) -> some View { Text(t).font(.system(size: 14.5, weight: .semibold)).foregroundColor(Look.ink).frame(width: 100, alignment: .leading) }
  func quick(_ t: String, _ go: @escaping () -> Void) -> some View {
    Button(t, action: go).buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundColor(Look.ink).padding(.horizontal, 8).frame(height: 28).background(RoundedRectangle(cornerRadius: 7).strokeBorder(Look.edge)).fixedSize()
  }
  var body: some View {
    HStack(spacing: 0) {
      VStack(spacing: 12) {
        HallView(m: m).frame(width: 300, height: 169).clipShape(RoundedRectangle(cornerRadius: 6)).shadow(radius: 8)
        Text(m.showing ? "The hall sees this now" : "This is what the hall will see").font(.system(size: 13)).foregroundColor(.white)
      }.frame(width: 340, height: 520).background(Look.dark)
      VStack(alignment: .leading, spacing: 0) {
        Title("Big screen for the hall", size: 27)
        Note(screens > 1 ? "Your projector or television is connected." : "No projector is connected. You can try it on this screen.", size: 14).padding(.top, 8)
        VStack(alignment: .leading, spacing: 17) {
          HStack {
            label("List")
            Picker("List", selection: $m.file) {
              Text("No list, only the clock").tag(URL?.none)
              ForEach(m.files, id: \.self) { f in Text(PrintModel.name(f) + ", " + when(modified(f))).tag(URL?.some(f)) }
            }.labelsHidden()
          }
          HStack { label("Round"); Stepper(value: $m.round, in: 1...99) { Text("\(m.round)").font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundColor(Look.ink) } }
          HStack(alignment: .top) {
            label("Starts").padding(.top, 5)
            VStack(alignment: .leading, spacing: 9) {
              HStack(spacing: 10) {
                if let start = m.start {
                  DatePicker("Starts", selection: Binding(get: { start }, set: { m.start = $0 }), displayedComponents: .hourAndMinute).labelsHidden().fixedSize()
                  quick("No countdown") { m.start = nil }
                } else { Text("No countdown").font(.system(size: 14)).foregroundColor(Look.soft).frame(height: 28) }
              }
              HStack(spacing: 7) { ForEach([5.0, 10, 15, 30], id: \.self) { n in quick("\(Int(n)) min") { m.begin(in: n) } } }
            }
          }
          HStack {
            label("Default time")
            Picker("Default time", selection: $m.late) { Text("Don't show").tag(0); ForEach([15, 30, 60], id: \.self) { Text("\($0) min after the start").tag($0) } }.labelsHidden().fixedSize()
          }
        }.padding(.top, 24)
        Spacer()
        HStack {
          Note(screens > 1 ? "" : "Press Esc to come back", size: 13); Spacer()
          Button(m.showing ? "Stop showing" : screens > 1 ? "Show in the hall" : "Try it here", action: toggle).buttonStyle(MainButton()).keyboardShortcut(.defaultAction).fixedSize()
        }
      }.padding(EdgeInsets(top: 44, leading: 32, bottom: 24, trailing: 30)).frame(width: 420, height: 520, alignment: .topLeading)
    }
    .onChange(of: m.late) { UserDefaults.standard.set($0, forKey: "DefaultTime") }
  }
}

// MARK: - Go back to an earlier copy

final class CopiesModel: ObservableObject {
  @Published var list: [Tournament]
  @Published var chosen = 0
  @Published var pick: String?
  @Published var done = ""
  var open: (URL) -> Void = { _ in }
  init(_ list: [Tournament]) { self.list = list; pick = list.first?.copies.first?.id }
  func restore() {
    guard list.indices.contains(chosen), let c = list[chosen].copies.first(where: { $0.id == pick }) else { return }
    do { let u = try Files.restore(c, of: list[chosen]); done = "Saved as \"\(u.deletingPathExtension().lastPathComponent)\". Your current file is still there."; open(u) }
    catch { done = "This copy could not be opened. Your current file is not changed." }
  }
}
struct CopiesView: View {
  @ObservedObject var m: CopiesModel
  var copies: [Copy] { m.list.indices.contains(m.chosen) ? m.list[m.chosen].copies : [] }
  var body: some View {
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 4) {
        Note("Your tournaments", size: 13).padding(.horizontal, 12).padding(.bottom, 4)
        ScrollView {
          VStack(spacing: 2) {
            ForEach(0..<m.list.count, id: \.self) { i in
              Button { m.chosen = i; m.pick = m.list[i].copies.first?.id; m.done = "" } label: {
                Text(m.list[i].name).fontWeight(i == m.chosen ? .semibold : .regular).lineLimit(1).truncationMode(.tail)
                  .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                  .foregroundColor(i == m.chosen ? Look.goInk : Look.ink).background(RoundedRectangle(cornerRadius: 10).fill(i == m.chosen ? Look.go : .clear)).contentShape(Rectangle())
              }.buttonStyle(PlainButtonStyle()).help(m.list[i].name).accessibilityAddTraits(i == m.chosen ? .isSelected : [])
            }
          }
        }
      }.font(.system(size: 15)).padding(EdgeInsets(top: 58, leading: 14, bottom: 20, trailing: 14)).frame(width: 212, height: 520, alignment: .topLeading).background(Look.panel)
      VStack(alignment: .leading, spacing: 0) {
        Title("Go back to an earlier copy", size: 29)
        Note(copies.isEmpty ? "There are no earlier copies of this tournament yet. Swiss-Manager saves one each time you pair a round or save." : "Swiss-Manager saves one each time you pair a round or save. Choose the one to open.").padding(.top, 10)
        ScrollView {
          VStack(spacing: 2) {
            ForEach(copies) { c in
              let on = c.id == m.pick
              Button { m.pick = c.id; m.done = "" } label: {
                HStack(spacing: 12) {
                  Image(systemName: on ? "largecircle.fill.circle" : "circle").foregroundColor(on ? Color(NSColor(hex: 0x1F5C42)) : Look.soft)
                  Text(when(c.date)).frame(width: 160, alignment: .leading)
                  Text(c.label).fontWeight(c.round == nil ? .regular : .semibold); Spacer()
                }.font(.system(size: 15)).padding(.horizontal, 14).frame(height: 44).foregroundColor(on ? Look.pieceInk : Look.ink)
                  .background(RoundedRectangle(cornerRadius: 10).fill(on ? Look.mark : .clear)).contentShape(Rectangle())
              }.buttonStyle(PlainButtonStyle()).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
            }
          }
        }.padding(.top, 16).padding(.horizontal, -14)
        HStack(spacing: 24) {
          Note(m.done.isEmpty ? "It opens as a new file. Your current file is not changed." : m.done, size: 13); Spacer(minLength: 0)
          Button("Open this copy") { m.restore() }.buttonStyle(MainButton()).keyboardShortcut(.defaultAction).fixedSize().disabled(m.pick == nil).opacity(m.pick == nil ? 0.4 : 1)
        }.padding(.top, 14)
      }.padding(EdgeInsets(top: 50, leading: 34, bottom: 26, trailing: 34)).frame(width: 548, height: 520, alignment: .topLeading)
    }
  }
}

// MARK: - Tournament check

/// good nil: still checking. link: an address to open instead of Settings.
struct CheckRow { var name: String, fact: String, good: Bool?, button: String? = nil, help: String? = nil, link: String? = nil }
final class CheckModel: ObservableObject {
  @Published var rows: [CheckRow] = []
  var settings: () -> Void = {}
  var open: () -> Void = {}
  var busy: Bool { rows.contains { $0.good == nil } }
  var bad: Int { rows.filter { $0.good == false }.count }
  static func ratingList(_ data: URL = Paths.data, now: Date = Date()) -> CheckRow {
    let file = data.appendingPathComponent("SwissManagerUniCode/SCHACH.INT"), f = DateFormatter(); f.dateFormat = "LLLL"
    let help = "In Swiss-Manager, open Rating Lists, then Update FIDE rating list."
    guard FileManager.default.fileExists(atPath: file.path) else { return CheckRow(name: "FIDE rating list", fact: "Not downloaded yet", good: false, button: "How to get it", help: help) }
    let date = modified(file), month = Calendar.current.dateInterval(of: .month, for: now)!.start
    if date >= month { return CheckRow(name: "FIDE rating list", fact: "Updated in \(f.string(from: date))", good: true) }
    return CheckRow(name: "FIDE rating list", fact: "You updated it in \(f.string(from: date)). The \(f.string(from: now)) list is out.", good: false, button: "How to update it", help: help)
  }
  /// The tournament that was saved last.
  static func tournament(_ list: [Tournament]) -> CheckRow {
    guard let t = list.first else { return CheckRow(name: "Your tournament", fact: "None yet. You can prepare it in Swiss-Manager now.", good: true) }
    return CheckRow(name: "Your tournament", fact: "\(t.name), saved \(when(modified(t.file)))", good: true)
  }
  /// From "lpstat -p" in English. A Mac without a printer is fine: lists still become a PDF.
  static func printing(pdf: Bool, lpstat: String) -> CheckRow {
    guard pdf else { return CheckRow(name: "Printing", fact: "The test page failed. Run Swiss-Manager Setup, then Repair.", good: false) }
    let lines = lpstat.split(separator: "\n").filter { $0.hasPrefix("printer ") }
    func name(_ l: Substring) -> String { (l.split(separator: " ").dropFirst().first ?? "").replacingOccurrences(of: "_", with: " ") }
    if let on = lines.first(where: { !$0.contains(" disabled ") }) { return CheckRow(name: "Printing", fact: "PDF works. Printer: \(name(on))\(lines.count > 1 ? " and \(lines.count - 1) more" : "")", good: true, button: "Print a test page", link: testPage) }
    if let off = lines.first { return CheckRow(name: "Printing", fact: "PDF works, but \(name(off)) is paused", good: false, button: "Open printers", link: printers) }
    return CheckRow(name: "Printing", fact: "PDF works. No printer is set up on this Mac.", good: true, button: "Add a printer", link: printers)
  }
  static let testPage = "test-page"
  static let printers = "x-apple.systempreferences:com.apple.Print-Scan-Settings.extension"
  static func website(_ ok: Bool, online: Bool) -> CheckRow {
    CheckRow(name: "chess-results.com", fact: ok ? "This Mac can reach it" : online ? "The website doesn't answer. Try again later." : "No internet. You need it to publish and for rating lists.", good: ok,
             button: ok || online ? nil : "Open Wi-Fi", link: "x-apple.systempreferences:com.apple.wifi-settings-extension")
  }
  /// From "pmset -g batt".
  static func power(_ batt: String, free: Int64) -> CheckRow {
    let percent = batt.range(of: "\\d+%", options: .regularExpression).map { String(batt[$0]) }
    let space = "\(free / 1_000_000_000) GB free"
    if free < 3_000_000_000 { return CheckRow(name: "Charger and space", fact: "Less than 3 GB left on this Mac", good: false) }
    if batt.contains("discharging") { return CheckRow(name: "Charger and space", fact: "On battery\(percent.map { ", \($0)" } ?? ""). Plug in your charger.", good: false) }
    return CheckRow(name: "Charger and space", fact: "Plugged in\(percent.map { ", \($0)" } ?? ""), \(space)", good: true)
  }
  static func copy() -> CheckRow {
    let name = "Copy outside this Mac"
    guard let folder = SecondCopy.folder else { return CheckRow(name: name, fact: "Tournaments are only on this Mac", good: false, button: "Choose a place") }
    guard let d = SecondCopy.newest, FileManager.default.fileExists(atPath: folder.path) else { return CheckRow(name: name, fact: "No copy found \(SecondCopy.place). Is it connected?", good: false, button: "Choose a place") }
    return CheckRow(name: name, fact: "\(SecondCopy.place.prefix(1).uppercased())\(SecondCopy.place.dropFirst()), from \(when(d))", good: true)
  }
  func check() {
    guard !busy else { return }
    rows = ["Your tournament", "FIDE rating list", "Swiss-Manager", "Printing", "chess-results.com", "Copy outside this Mac", "Charger and space"].map { CheckRow(name: $0, fact: "Checking...", good: nil) }
    func later(_ i: Int, _ work: @escaping () -> CheckRow) { DispatchQueue.global().async { let row = work(); DispatchQueue.main.async { self.rows[i] = row } } }
    rows[1] = Self.ratingList(); rows[5] = Self.copy()
    later(0) { Self.tournament(Files.tournaments()) }
    let version = Report.swissVersion
    Versions.latest { list in
      let ok = (Versions.builtIn.tested + (list?.tested ?? [])).contains(version)
      self.rows[2] = CheckRow(name: "Swiss-Manager", fact: ok ? "Version \(version), tested on Mac" : "Version \(version) is not tested on Mac yet", good: ok)
    }
    later(3) { Self.printing(pdf: Self.printTest(), lpstat: run("/usr/bin/env", ["LC_ALL=C", "/usr/bin/lpstat", "-p"]).text) }
    later(4) {
      let ok = run("/usr/bin/curl", ["-sIL", "-o", "/dev/null", "--max-time", "10", "https://chess-results.com"]).code == 0
      return Self.website(ok, online: ok || run("/sbin/route", ["-n", "get", "default"]).code == 0)
    }
    later(6) {
      let free = (try? Paths.home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? .max
      return Self.power(run("/usr/bin/pmset", ["-g", "batt"]).text, free: free)
    }
  }
  // What no computer can check. Seven lines, so that the pawn needs seven moves to become a queen.
  static let hall = [("Practice", "I ran a practice tournament on this Mac"), ("Players", "Names, ratings and federations are checked"), ("Paper", "I printed a page on the printer in the hall"),
                     ("Power", "I have my charger and an extension lead"), ("USB stick", "I have a stick for copies of the tournament"), ("Internet", "My phone can help if the hall's internet fails"),
                     ("Plan B", "Another computer with Swiss-Manager can take over")]
  static let round = [("Absent players", "Players who can't come are excluded"), ("Pairing", "The round is paired, and I read it through"), ("Pairings out", "Printed for the wall or sent to the group"),
                      ("No-shows", "Players who didn't arrive are marked"), ("Results", "All results are in and match the slips"), ("Standings", "Printed before I pair the next round"),
                      ("Saved", "The tournament is saved")]
  @Published var tab = 0   // this Mac, in the hall, each round
  @Published var number = max(1, UserDefaults.standard.integer(forKey: "RoundNumber"))
  var list: [(String, String)] { tab == 1 ? Self.hall : Self.round }
  func go(to n: Int) { number = n; UserDefaults.standard.set(n, forKey: "RoundNumber"); clearTicks() }
  @Published var ticks = Set(UserDefaults.standard.stringArray(forKey: "HallTicks") ?? [])
  func tick(_ name: String) { if ticks.remove(name) == nil { ticks.insert(name) }; UserDefaults.standard.set(ticks.sorted(), forKey: "HallTicks") }
  func clearTicks() { ticks.subtract(list.map(\.0)); UserDefaults.standard.set(ticks.sorted(), forKey: "HallTicks") }
  var moves: Int { tab > 0 ? list.filter { ticks.contains($0.0) }.count : rows.filter { $0.good == true }.count }
  static func printTest() -> Bool {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("smm-check-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = [Paths.support.appendingPathComponent("pdf-printing/print-to-pdf").path]
    p.environment = ProcessInfo.processInfo.environment.merging(["SMM_PRINT_NO_OPEN": "1", "SMM_PRINT_DIR": folder.path]) { $1 }
    p.standardInput = pipe; p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return false }
    try? pipe.fileHandleForWriting.write(contentsOf: Data("%!PS-Adobe-3.0\n%%Title: (Check)\n%%EndComments\n/Helvetica findfont 20 scalefont setfont 72 700 moveto (Swiss-Manager check) show showpage\n".utf8))
    try? pipe.fileHandleForWriting.close(); p.waitUntilExit()
    let made = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    return made.contains { PDFDocument(url: $0)?.pageCount == 1 }
  }
}
/// Three files of a board. The pawn goes up one square for each thing that is ready, and becomes a queen on the last.
struct ClimbBoard: View {
  let moves: Int
  @Environment(\.accessibilityReduceMotion) var still
  var body: some View {
    let rank = min(moves, 7), side: CGFloat = 65
    return ZStack(alignment: .topLeading) {
      ForEach(0..<24, id: \.self) { i in
        let row = i / 3, file = i % 3, dark = (row + file) % 2 == 0
        (dark ? Look.dark : Look.light).overlay(
          Text(file == 0 ? "\(8 - row)" : "").font(.system(size: 11, weight: .semibold)).foregroundColor(dark ? .white.opacity(0.85) : Look.dark).padding(5), alignment: .bottomLeading)
          .frame(width: side, height: side).offset(x: CGFloat(file) * side, y: CGFloat(row) * side)
      }
      ZStack { Look.mark; PieceView(piece: rank == 7 ? .queen : .pawn, size: 50) }.frame(width: side, height: side).offset(x: side, y: CGFloat(7 - rank) * side)
        .animation(still ? nil : .spring(response: 0.45, dampingFraction: 0.75), value: rank)
    }.frame(width: 3 * side, height: 8 * side, alignment: .topLeading).accessibilityHidden(true)
  }
}
struct CheckView: View {
  @ObservedObject var m: CheckModel
  func mark(_ good: Bool?) -> some View {
    ZStack {
      RoundedRectangle(cornerRadius: 6).fill(good == true ? Look.go : good == false ? Look.mark : Color.clear)
      if good == nil { RoundedRectangle(cornerRadius: 6).strokeBorder(Look.edge, lineWidth: 1.5) }
      if good == true { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundColor(Look.goInk) }
      if good == false { Text("!").font(.system(size: 16, weight: .bold)).foregroundColor(Look.pieceInk) }
    }.frame(width: 24, height: 24)
  }
  func line(_ name: String, _ fact: String, _ good: Bool?) -> some View {
    HStack(spacing: 14) {
      mark(good)
      VStack(alignment: .leading, spacing: 1) {
        Text(name).font(.system(size: 14.5, weight: .semibold)).foregroundColor(Look.ink)
        Text(fact).font(.system(size: 13.5)).foregroundColor(Look.soft).lineLimit(1).minimumScaleFactor(0.85)
      }
    }
  }
  func tab(_ name: String, _ n: Int) -> some View {
    Button { m.tab = n } label: {
      Text(name).font(.system(size: 13, weight: .semibold)).foregroundColor(m.tab == n ? Look.goInk : Look.soft).padding(.horizontal, 14).frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 7).fill(m.tab == n ? Look.go : Color.clear)).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(m.tab == n ? .isSelected : [])
  }
  var title: String {
    if m.tab == 1 { return m.moves == 7 ? "Ready for the hall" : "Before you go to the hall" }
    if m.tab == 2 { return m.moves == 7 ? "Round \(m.number) is done" : "Round \(m.number)" }
    return m.busy ? "Checking this Mac" : m.bad == 0 ? "Ready for round 1" : m.bad == 1 ? "One thing to do" : "\(m.bad) things to do"
  }
  var note: String {
    if m.tab > 0 { return m.moves < 7 ? "Tick what is done. \(m.moves) of 7." : m.tab == 1 ? "Good luck with your tournament." : "Give players a moment to check the standings." }
    return m.busy ? "This takes a few seconds." : m.bad == 0 ? "Everything on this Mac is fine." : "Everything else on this Mac is fine."
  }
  var body: some View {
    HStack(spacing: 0) {
      ClimbBoard(moves: m.moves)
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 4) { tab("This Mac", 0); tab("In the hall", 1); tab("Each round", 2) }.padding(3).background(RoundedRectangle(cornerRadius: 10).fill(Look.panel))
        Title(title, size: 27).padding(.top, 14)
        Note(note, size: 14).padding(.top, 4).padding(.bottom, 10)
        if m.tab > 0 {
          ForEach(m.list, id: \.0) { item in
            Button { m.tick(item.0) } label: { HStack { line(item.0, item.1, m.ticks.contains(item.0) ? true : nil); Spacer() }.frame(height: 44).contentShape(Rectangle()) }
              .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityValue(m.ticks.contains(item.0) ? "Done" : "Not done")
          }
        } else {
          ForEach(0..<m.rows.count, id: \.self) { i in
            HStack {
              line(m.rows[i].name, m.rows[i].fact, m.rows[i].good).accessibilityElement(children: .combine).accessibilityValue(m.rows[i].good == false ? "To do" : m.rows[i].good == true ? "Ready" : "Checking")
              Spacer(minLength: 8)
              if let b = m.rows[i].button {
                Button(b) {
                  if m.rows[i].link == CheckModel.testPage { PrintModel.operation(PrintModel.testPage(), title: "Test page")?.run() }
                  else if let l = m.rows[i].link.flatMap(URL.init(string:)) { NSWorkspace.shared.open(l) }
                  else if let help = m.rows[i].help { m.rows[i].fact = help; m.rows[i].button = nil } else { m.settings() }
                }.buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundColor(Look.ink).padding(.horizontal, 11).frame(height: 28)
                  .background(RoundedRectangle(cornerRadius: 7).strokeBorder(Look.edge)).fixedSize()
              }
            }.frame(height: 44)
          }
        }
        Spacer(minLength: 0)
        HStack(spacing: 10) {
          Spacer()
          if m.tab == 2, m.moves == 7 { Button("Next round") { m.go(to: m.number + 1) }.buttonStyle(QuietButton()).fixedSize() }
          else if m.tab == 2, m.moves == 0, m.number > 1 { Button("Back to round 1") { m.go(to: 1) }.buttonStyle(QuietButton()).fixedSize() }
          else if m.tab > 0 { Button("Start again") { m.clearTicks() }.buttonStyle(QuietButton()).fixedSize().disabled(m.moves == 0).opacity(m.moves == 0 ? 0.4 : 1) }
          else { Button("Check again") { m.check() }.buttonStyle(QuietButton()).fixedSize().disabled(m.busy).opacity(m.busy ? 0.4 : 1) }
          Button("Open Swiss-Manager") { m.open() }.buttonStyle(MainButton()).keyboardShortcut(.defaultAction).fixedSize()
        }
      }.padding(EdgeInsets(top: 20, leading: 30, bottom: 18, trailing: 28))
    }.frame(width: 760, height: 520, alignment: .topLeading)
  }
}

// MARK: - Settings

/// Swiss-Manager's own numbers for its languages, read from its language window.
let languages: [(String, Int)] = [
  ("English", 1), ("Deutsch", 0), ("Français", 3), ("Español", 9), ("Português", 14),
  ("Italiano", 13), ("Русский", 12), ("Polski", 7), ("Türkçe", 4), ("Українська", 26),
  ("Magyar", 11), ("Čeština", 5), ("Svenska", 31), ("Română", 20), ("Hrvatski", 8),
  ("Slovenčina", 10), ("Slovenščina", 2), ("Srpski", 6), ("Dansk", 29), ("Ελληνικά", 15),
  ("فارسی", 17), ("Tiếng Việt", 21), ("中文", 25)
]
final class SettingsModel: ObservableObject {
  @Published var size = 0
  @Published var language = 1
  @Published var place = 0            // 0 this Mac, 1 iCloud Drive, 2 chosen folder
  @Published var version = ""
  @Published var status = ""
  @Published var previous = ""
  var saved = true
  var goBack: () -> Void = {}
  static let points = [96, 120, 144]
  func load() {
    place = SecondCopy.folder == nil ? 0 : SecondCopy.place == "in iCloud Drive" ? 1 : 2
    version = Report.swissVersion
    status = Versions.builtIn.tested.contains(version) ? "Tested on Mac" : "Not tested on Mac yet"
    previous = Self.previousVersion ?? ""
    DispatchQueue.global().async {
      let dpi = Wine.number(Wine.desktop, "LogPixels") ?? 96, lang = Wine.number(Wine.settings, "LanguageUC") ?? 1
      DispatchQueue.main.async { self.size = Self.points.firstIndex(of: dpi) ?? 0; self.language = lang }
    }
  }
  static var previousVersion: String? {
    guard let exe = Paths.exe else { return nil }
    guard let inside = exe.path.components(separatedBy: "/SwissManagerMac/prefix/").last else { return nil }
    return programVersion(Paths.previous.appendingPathComponent(inside))
  }
  func setSize(_ n: Int) { size = n; let v = Self.points[n]; DispatchQueue.global().async { Wine.setNumber(Wine.desktop, "LogPixels", v) } }
  func setLanguage(_ n: Int) { language = n; DispatchQueue.global().async { Wine.setNumber(Wine.settings, "LanguageUC", n) } }
  func setPlace(_ n: Int) {
    if n == 0 { SecondCopy.folder = nil; place = 0; return }
    if n == 1, let i = SecondCopy.iCloud { place = 1; SecondCopy.folder = i }
    else {
      let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
      p.prompt = "Use this place"; p.message = "Choose your USB stick or a folder. macOS may ask you to allow it. The copies contain players' dates of birth, so choose a place that only you use."
      p.directoryURL = URL(fileURLWithPath: "/Volumes")
      guard p.runModal() == .OK, let u = p.url else { objectWillChange.send(); return }
      place = 2; SecondCopy.folder = u
    }
    DispatchQueue.global(qos: .utility).async { SecondCopy.update() }
  }
}
struct SettingsView: View {
  @ObservedObject var m: SettingsModel
  let games = [("Adeyemi", "1 : 0", "Okafor"), ("Bello", "½ : ½", "Santos"), ("Eze", "0 : 1", "Novak"), ("Danjuma", "1 : 0", "Müller"), ("Ọlájídé", "½ : ½", "Šarić"), ("Obi", "1 : 0", "Haddad"), ("Musa", "0 : 1", "Costa"), ("Ade", "1 : 0", "Kim")]
  func row<V: View>(_ name: String, _ sub: String = "", @ViewBuilder _ control: () -> V) -> some View {
    VStack(spacing: 0) {
      Look.line.frame(height: 1)
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(name).font(.system(size: 15, weight: .semibold)).foregroundColor(Look.ink).fixedSize(horizontal: false, vertical: true)
          if !sub.isEmpty { Note(sub, size: 13) }
        }
        Spacer(minLength: 14); control().frame(width: 176)
      }.frame(height: 75)
    }
  }
  var body: some View {
    let font = [12, 15, 18.5][m.size] as CGFloat
    return HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 0) {
        Text("Results, round 3").fontWeight(.bold).padding(.bottom, font * 0.7)
        ForEach(0..<games.count, id: \.self) { i in
          VStack(spacing: 0) {
            Color(NSColor(hex: 0xD9E0DB)).frame(height: 1)
            HStack { Text(games[i].0); Spacer(); Text(games[i].2) }.overlay(Text(games[i].1).fontWeight(.semibold)).padding(.vertical, font * 0.5)
          }
        }
      }.font(.system(size: font)).foregroundColor(Look.pieceInk).padding(EdgeInsets(top: 18, leading: 16, bottom: 0, trailing: 16))
        .frame(width: 248, height: 372, alignment: .topLeading).background(Color.white).clipped().accessibilityHidden(true)
        .frame(width: 300, height: 520).background(Look.dark)
      VStack(alignment: .leading, spacing: 0) {
        Title("Settings", size: 29)
        Text("Text size in Swiss-Manager").font(.system(size: 15, weight: .semibold)).foregroundColor(Look.ink).padding(.top, 20)
        HStack(spacing: 2) {
          ForEach(0..<3, id: \.self) { i in
            Button { m.setSize(i) } label: {
              Text(["Normal", "Large", "Extra large"][i]).font(.system(size: 14.5, weight: i == m.size ? .semibold : .medium)).frame(maxWidth: .infinity, minHeight: 40)
                .foregroundColor(i == m.size ? Look.goInk : Look.ink).background(RoundedRectangle(cornerRadius: 8).fill(i == m.size ? Look.go : .clear)).contentShape(Rectangle())
            }.buttonStyle(PlainButtonStyle()).accessibilityAddTraits(i == m.size ? .isSelected : [])
          }
        }.padding(3).background(RoundedRectangle(cornerRadius: 11).fill(Look.line)).padding(.top, 8)
        Note("Used the next time Swiss-Manager opens", size: 13).padding(.top, 8).padding(.bottom, 16)
        row("Second copy of your tournaments", m.place == 0 ? "" : "Saved \(SecondCopy.place)") {
          Picker("", selection: Binding(get: { m.place }, set: { m.setPlace($0) })) {
            Text("Only on this Mac").tag(0)
            if SecondCopy.iCloud != nil { Text("iCloud Drive").tag(1) }
            Text("USB stick or folder...").tag(2)
          }.labelsHidden().accessibilityLabel("Second copy of your tournaments")
        }
        row("Language") {
          Picker("", selection: Binding(get: { m.language }, set: { m.setLanguage($0) })) { ForEach(languages, id: \.1) { Text($0.0).tag($0.1) } }.labelsHidden().accessibilityLabel("Language of Swiss-Manager")
        }
        row("Swiss\u{2011}Manager \(m.version)", m.status) {
          Button("Go back a version") { m.goBack() }.buttonStyle(QuietButton(width: 176)).disabled(m.previous.isEmpty).opacity(m.previous.isEmpty ? 0.4 : 1)
        }
      }.padding(EdgeInsets(top: 50, leading: 34, bottom: 20, trailing: 34)).frame(width: 460, height: 520, alignment: .topLeading)
    }
  }
}

// MARK: - App

final class StarterApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
  var wine: Process?, started = Date(), shown = false, retried = false, swapWanted = false, waiting: [URL] = []
  var opening: NSPanel?, status: NSStatusItem?, printing: PrintModel?, big: BigScreen?, hall: HallModel?, timer: Timer?, busy = false, ticks = 0
  var windows: [String: NSWindow] = [:]
  let lastPrint = Paths.support.appendingPathComponent("last-print"), pidFile = Paths.support.appendingPathComponent("starter.pid")
  var lastPrintDate = Date.distantPast
  let keepPlace = KeepPlace(bundle: Bundle.main.bundleIdentifier ?? "")

  func applicationDidFinishLaunching(_ n: Notification) {
    let bar = standardMenu("Swiss-Manager"), help = NSMenuItem(), menu = NSMenu(title: "Tournament")
    menu.delegate = self; help.submenu = menu; bar.insertItem(help, at: 2); NSApp.mainMenu = bar   // the pawn's menu, also for the keyboard
    guard Paths.exe != nil, FileManager.default.isExecutableFile(atPath: Paths.wineBin.appendingPathComponent("wine").path) else {
      let setup = URL(fileURLWithPath: "/Applications/Swiss-Manager Setup.app"), there = FileManager.default.fileExists(atPath: setup.path)
      if alert("Swiss-Manager is not set up for this account", there ? "Setup does this in a few minutes." : "Download Setup from the project page and run it.", [there ? "Open Setup" : "Open the page", "Quit"]) == 0 {
        NSWorkspace.shared.open(there ? setup : URL(string: Project.site + "/docs/start/install")!)
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { NSApp.terminate(nil) }; return
    }
    if setupIsWorking {
      alert("Setup is still working", "Wait until it says that Swiss-Manager is ready, then open it again."); NSApp.terminate(nil); return
    }
    if swissWindow != nil, wine == nil { bringForward() }   // left open by an earlier start
    lastPrintDate = modified(lastPrint)
    try? String(getpid()).write(to: pidFile, atomically: true, encoding: .utf8)
    makeStatusItem()
    _ = Worked.network
    keepPlace.begin()
    if swissWindow == nil { start(waiting) } else { waiting.forEach { start([$0]) } }
    waiting = []
    timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() }
  }
  var setupIsWorking: Bool {
    guard let text = try? FileManager.default.destinationOfSymbolicLink(atPath: Paths.support.appendingPathComponent(".setup.lock").path), let pid = Int32(text) else { return false }
    return run("/bin/ps", ["-p", String(pid), "-o", "command="]).text.contains("install.sh")
  }

  // Double-clicked tournaments, and a second double-click on the app.
  func application(_ app: NSApplication, open urls: [URL]) {
    let files = urls.filter { $0.isFileURL && tournamentTypes.contains($0.pathExtension.lowercased()) }
    if timer == nil { waiting += files } else { files.forEach(openTournament) }
  }
  func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
    // closed, but a window of this app is still there: a click on the app opens Swiss-Manager again
    if timer != nil, shown, swissWindow == nil, wine?.isRunning != true { windows[question]?.close(); start() } else { bringForward() }
    return false
  }
  func openTournament(_ file: URL) { start([file]) }

  /// The Swiss-Manager window. CFProcessPath makes macOS treat it as this app, so
  /// there is one Dock icon with the right name.
  var swissWindow: NSRunningApplication? {
    NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == Bundle.main.bundleIdentifier && $0.processIdentifier != getpid() && $0.activationPolicy == .regular }
  }
  func bringForward() { swissWindow?.activate(options: [.activateAllWindows, .activateIgnoringOtherApps]) }

  func start(_ files: [URL] = []) {
    guard let exe = Paths.exe else { return }
    let p = Process()
    p.executableURL = Paths.wineBin.appendingPathComponent("wine")
    p.arguments = [exe.path] + files.prefix(1).map(Wine.windowsPath)
    p.currentDirectoryURL = exe.deletingLastPathComponent()
    p.environment = Wine.environment(["CFProcessPath": Bundle.main.executablePath ?? ""])
    p.standardInput = FileHandle.nullDevice
    if let log = openLog() { p.standardOutput = log; p.standardError = log }
    let first = wine?.isRunning != true
    do { try p.run() } catch { alert("Swiss-Manager could not start", "Run Swiss-Manager Setup and click Repair."); NSApp.terminate(nil); return }
    guard first else { extra.append(p); return }
    wine = p; started = Date(); shown = false; asked = false; windows[question]?.close()
    showOpening()
    if files.count > 1 { files.dropFirst().forEach(openTournament) }
  }
  var extra: [Process] = []   // further windows, one for each double-clicked tournament
  func openLog() -> FileHandle? {
    let fm = FileManager.default, log = Paths.log
    try? fm.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
    // Keep the log from growing for ever: 1 MB, and one older copy.
    if let size = (try? fm.attributesOfItem(atPath: log.path))?[.size] as? Int, size > 1_048_576 {
      let old = URL(fileURLWithPath: log.path + ".old"); try? fm.removeItem(at: old); try? fm.moveItem(at: log, to: old)
    }
    let fd = Darwin.open(log.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
    guard fd >= 0 else { return nil }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true), stamp = DateFormatter()
    stamp.locale = Locale(identifier: "en_US_POSIX"); stamp.dateFormat = "yyyy-MM-dd HH:mm:ss"
    try? handle.write(contentsOf: Data("=== \(stamp.string(from: Date())) Swiss-Manager \(Report.swissVersion), Setup \(Project.version), \(macDescription)\n".utf8))
    return handle
  }
  func tidyLog() {
    guard let data = try? Data(contentsOf: Paths.log) else { return }
    try? withoutUserName(String(decoding: data, as: UTF8.self)).write(to: Paths.log, atomically: true, encoding: .utf8)
  }
  func showOpening() {
    let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 165), styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
    p.titlebarAppearsTransparent = true; p.titleVisibility = .hidden; p.title = "Opening Swiss-Manager"; p.level = .floating; p.isReleasedWhenClosed = false; p.hidesOnDeactivate = false
    p.contentView = box(OpeningView(), 440, 165)
    p.setContentSize(NSSize(width: 440, height: 165)); p.center(); p.orderFrontRegardless()
    opening = p
  }

  func tick() {
    ticks += 1
    if !shown {
      if swissWindow != nil {
        shown = true; opening?.close(); opening = nil; bringForward()
      } else if wine?.isRunning != true { failedToOpen(); return }
      else if Date().timeIntervalSince(started) > 60 { opening?.close(); opening = nil }
    }
    let date = modified(lastPrint)
    if date > lastPrintDate {
      lastPrintDate = date
      if let path = try? String(contentsOf: lastPrint, encoding: .utf8) { showPrint(URL(fileURLWithPath: path.trimmingCharacters(in: .newlines))) }
    }
    if ticks % 6 == 0, !busy {   // every 3 seconds, away from the main thread
      busy = true
      DispatchQueue.global(qos: .utility).async {
        Files.fixExcelNames(); SecondCopy.update()
        DispatchQueue.main.async { self.busy = false }
      }
    }
    if shown, wine?.isRunning != true, !extra.contains(where: \.isRunning), swissWindow == nil { closed() }
  }
  func failedToOpen() {
    opening?.close(); opening = nil
    guard let w = wine else { return }
    if !retried, Date().timeIntervalSince(started) < 15 { retried = true; start(); return }
    timer?.invalidate()
    tidyLog()
    let c = alert("Swiss-Manager closed unexpectedly", "It ended with code \(w.terminationStatus) before its window opened. Your tournaments are not affected.", ["Open again", "Report a problem", "Quit"])
    if c == 0 { retried = false; start(); timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() } }
    else { if c == 1 { Report.start() }; NSApp.terminate(nil) }
  }
  // One question when a tournament is closed, never while one is open. See Worked.swift.
  let question = "Did it work?"
  var asked = false
  func askIfItWorked() {
    asked = true
    let s = Worked.State.load()
    guard Worked.due(s, paired: Worked.paired(since: started), listed: Worked.listed(since: started), online: Worked.network.currentPath.status == .satisfied) else { return }
    Worked.shown(s).save()
    let close = { [weak self] in _ = self?.windows[self?.question ?? ""]?.close() }
    show(question, width: WorkedView.size.width, height: WorkedView.size.height, WorkedView(worked: { close(); Worked.open() }, wrong: { Worked.answered(.load()).save(); close(); Report.start() }, later: close))
  }
  /// Swiss-Manager was closed by the user.
  func closed() {
    if swapWanted { swapWanted = false; swapVersions(); return }
    if !asked { askIfItWorked() }
    if windows.values.contains(where: \.isVisible) || big?.isVisible == true { return }   // for example the print window
    timer?.invalidate(); timer = nil
    tidyLog()
    DispatchQueue.global().async {
      Thread.sleep(forTimeInterval: 5.5)   // the last save must be 5 seconds old
      Files.fixExcelNames(); SecondCopy.update()
      DispatchQueue.main.async { if self.swissWindow == nil { NSApp.terminate(nil) } }
    }
  }
  func applicationWillTerminate(_ n: Notification) {
    if (try? String(contentsOf: pidFile, encoding: .utf8)) == String(getpid()) { try? FileManager.default.removeItem(at: pidFile) }
  }

  // MARK: Menu

  func makeStatusItem() {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength), menu = NSMenu()
    item.button?.image = Piece.menuBarImage; item.button?.toolTip = "Swiss-Manager"
    menu.delegate = self; item.menu = menu; status = item
  }
  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    func add(_ t: String, _ s: Selector) { let i = NSMenuItem(title: t, action: s, keyEquivalent: ""); i.target = self; menu.addItem(i) }
    if newestPrint != nil {
      add("Print the last list again", #selector(printAgain))
      menu.addItem(.separator())
    }
    add("Tournament check", #selector(check)); add("Arbiter tools", #selector(tools)); add("Big screen for the hall", #selector(bigScreen)); add("Go back to an earlier copy", #selector(copies)); add("Open my tournaments folder", #selector(folder))
    menu.addItem(.separator())
    add("Settings", #selector(settings)); add("Look for updates", #selector(updates)); add("Report a problem", #selector(report)); add("It works on my Mac", #selector(itWorks)); add("About", #selector(about))
    if URL(string: Project.tip) != nil { add("Leave a tip", #selector(leaveTip)) }
  }
  var newestPrint: URL? {
    ((try? FileManager.default.contentsOfDirectory(at: Paths.printed, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).filter { $0.pathExtension.lowercased() == "pdf" }.max { modified($0) < modified($1) }
  }
  func show<V: View>(_ name: String, width: CGFloat = 760, height: CGFloat = 520, _ view: V) {
    windows[name]?.close()
    let w = makeWindow(name, width: width, height: height, view); windows[name] = w
    NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil); w.orderFrontRegardless()
  }
  func showPrint(_ file: URL) {
    guard FileManager.default.fileExists(atPath: file.path) else { return }
    let m = PrintModel(file, printer: NSPrinter.printerNames.isEmpty ? nil : NSPrintInfo.defaultPrinter?.name ?? NSPrinter.printerNames[0]); printing = m
    show("Your list", width: PrintView.size.width, height: PrintView.size.height, PrintView(m: m) { [weak self] in   // the Share button
      guard let view = self?.windows["Your list"]?.contentView else { return }
      NSSharingServicePicker(items: [m.file]).show(relativeTo: NSRect(x: 620, y: view.isFlipped ? 420 : 240, width: 200, height: 1), of: view, preferredEdge: .maxY)
    })
    m.window = windows["Your list"]
  }
  @objc func printAgain() { newestPrint.map(showPrint) }
  @objc func tools() {
    if let w = windows["Arbiter tools"], w.isVisible { NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil); return }
    guard let w = ToolsWindow() else { _ = alert("The arbiter tools are missing", "Open Swiss-Manager Setup and click Repair. Your tournaments stay as they are."); return }
    windows["Arbiter tools"] = w; NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil); w.orderFrontRegardless()
  }
  @objc func bigScreen() {
    let lists = ((try? FileManager.default.contentsOfDirectory(at: Paths.printed, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).filter { $0.pathExtension.lowercased() == "pdf" }.sorted { modified($0) > modified($1) }
    // Keep a running countdown when the window is opened again, and offer the new lists.
    let old = hall, m = HallModel(Array(lists.prefix(12)))
    let wasOn = big?.isVisible == true
    if let old = old { m.start = old.start; if wasOn { m.round = old.round; m.file = old.file } }
    big?.close(); old?.stop(); hall = m; m.run()
    if wasOn { showInHall(m) }
    show("Big screen for the hall", HallControl(m: m) { [weak self] in
      guard let self = self else { return }
      if m.showing { self.big?.close() } else { self.showInHall(m) }
    })
  }
  func showInHall(_ m: HallModel) {
    let screens = NSScreen.screens
    let b = BigScreen(m, on: screens.count > 1 ? screens[1] : screens[0]); big = b
    if screens.count > 1 { b.orderFrontRegardless() } else { NSApp.activate(ignoringOtherApps: true); b.makeKeyAndOrderFront(nil) }
  }
  @objc func check() {
    let m = CheckModel(); m.settings = { [weak self] in self?.settings() }
    m.open = { [weak self] in self?.windows["Tournament check"]?.close(); self?.bringForward() }
    show("Tournament check", CheckView(m: m)); m.check()
  }
  @objc func copies() {
    let list = Files.tournaments()
    if list.isEmpty { alert("No tournaments yet", "Tournaments in the Swiss-Manager folder appear here after you save them."); return }
    let m = CopiesModel(list.filter { !$0.copies.isEmpty } + list.filter { $0.copies.isEmpty }); m.open = { [weak self] in self?.openTournament($0) }
    show("Earlier copies", CopiesView(m: m))
  }
  @objc func folder() { NSWorkspace.shared.open(Paths.data) }
  @objc func settings() {
    let m = SettingsModel(); m.load(); m.goBack = { [weak self] in self?.askToGoBack() }
    show("Settings", SettingsView(m: m))
  }
  @objc func report() { Report.start() }
  @objc func itWorks() { Worked.open() }
  @objc func about() { showAbout() }
  @objc func leaveTip() { URL(string: Project.tip).map { _ = NSWorkspace.shared.open($0) } }
  @objc func updates() {
    Versions.latest { list in
      guard let list = list else { alert("The project page can't be reached", "Check your internet connection and try again."); return }
      if isNewer(list.setup, than: Project.version) {
        if alert("Version \(list.setup) for Mac is ready", "You have \(Project.version). Download it, open Setup and click Repair.", ["Open the page", "Later"]) == 0 { NSWorkspace.shared.open(URL(string: Project.site + "/docs/start/install")!) }
      } else if let best = list.tested.max(by: { isNewer($1, than: $0) }), isNewer(best, than: Report.swissVersion) {
        if alert("Swiss-Manager \(best) is ready", "You have \(Report.swissVersion). Quit Swiss-Manager, then click Update in Setup.", ["Open Setup", "Later"]) == 0 { NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Swiss-Manager Setup.app")) }
      } else { alert("You are up to date", "Swiss-Manager \(Report.swissVersion), version \(Project.version) for Mac.") }
    }
  }

  // MARK: Go back a version

  func askToGoBack() {
    guard let old = SettingsModel.previousVersion else { return }
    if alert("Go back to Swiss-Manager \(old)?", "Your tournaments stay as they are. Settings and your licence activation go back to how they were before the last update.\n\nSave your tournament and quit Swiss-Manager. The older version then opens by itself. You can switch back the same way.", ["Go back", "Cancel"]) == 0 {
      swapWanted = true; windows["Settings"]?.close(); bringForward()
    }
  }
  func swapVersions() {
    _ = run(Paths.wineBin.appendingPathComponent("wineserver").path, ["-w"], environment: Wine.environment(), seconds: 30)
    let fm = FileManager.default, middle = Paths.support.appendingPathComponent(".swap")
    do {
      try fm.moveItem(at: Paths.prefix, to: middle)
      do { try fm.moveItem(at: Paths.previous, to: Paths.prefix) } catch { try fm.moveItem(at: middle, to: Paths.prefix); throw error }
      try fm.moveItem(at: middle, to: Paths.previous)
    } catch { alert("The older version could not be put back", "Nothing was changed.") }
    retried = false; start()
  }
}

@main enum Main {
  static func main() {
    let app = NSApplication.shared
    let a = CommandLine.arguments
    if a.count > 2, a[1] == "--snapshots" { app.setActivationPolicy(.prohibited); snapshots(URL(fileURLWithPath: a[2]), a.count > 3 ? URL(fileURLWithPath: a[3]) : nil); return }
    if a.count > 2, a[1] == "--self-test" { exit(selfTest(URL(fileURLWithPath: a[2])) ? 0 : 1) }
    app.setActivationPolicy(.accessory)
    let delegate = StarterApp()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
  static func snapshots(_ folder: URL, _ pdf: URL?) {
    for dark in [false, true] {
      func save<V: View>(_ name: String, _ v: V, _ w: CGFloat = 760, _ h: CGFloat = 520) { snapshot(v, width: w, height: h, dark: dark, to: folder.appendingPathComponent((dark ? "dark-" : "") + name + ".png")) }
      save("opening-panel", OpeningView(), 440, 165); save("did-it-work", WorkedView(), WorkedView.size.width, WorkedView.size.height)
      if let pdf = pdf { let w = PrintView.size.width, h = PrintView.size.height, one = PrintModel(pdf, printer: "HP LaserJet")
        save("after-print", PrintView(m: one), w, h); one.copied = one.pages; one.large = true; one.page = 1; save("after-print-copied", PrintView(m: one), w, h); save("after-print-no-printer", PrintView(m: PrintModel(pdf)), w, h) }
      func c(_ min: Double, _ r: Int?) -> Copy { Copy(file: URL(fileURLWithPath: "/x\(min)"), date: Date(timeIntervalSinceNow: -min * 60), round: r) }
      let t = { (n: String, c: [Copy]) in Tournament(file: URL(fileURLWithPath: "/\(n).TUNx"), copies: c) }
      save("earlier-copy", CopiesView(m: CopiesModel([t("Lagos Open", [c(3, nil), c(12, 3), c(159, 2), c(286, 1)]), t("Club Championship", []), t("Schools Under 12", [])])))
      let k = CheckModel()
      let usual = [CheckRow(name: "Your tournament", fact: "Lagos Open, saved today, 08:41", good: true), CheckRow(name: "FIDE rating list", fact: "Updated in December", good: true), CheckRow(name: "Swiss-Manager", fact: "Version 15.0.0.17, tested on Mac", good: true),
                   CheckModel.printing(pdf: true, lpstat: "printer HP_LaserJet is idle.  enabled since today"), CheckRow(name: "chess-results.com", fact: "This Mac can reach it", good: true),
                   CheckRow(name: "Copy outside this Mac", fact: "On USB STICK, from today, 08:50", good: true), CheckModel.power("100%; charged", free: 120_000_000_000)]
      k.rows = usual; save("check-ready", CheckView(m: k))
      k.rows[1] = CheckRow(name: "FIDE rating list", fact: "You updated it in November. The December list is out.", good: false, button: "How to update it"); k.rows[3] = CheckModel.printing(pdf: true, lpstat: "")
      k.rows[5] = CheckRow(name: "Copy outside this Mac", fact: "Tournaments are only on this Mac", good: false, button: "Choose a place"); save("check-to-do", CheckView(m: k))
      k.tab = 1; k.ticks = ["Practice", "Players", "Power"]; save("check-hall", CheckView(m: k))
      k.tab = 2; k.number = 3; k.ticks = ["Absent players", "Pairing", "Pairings out", "No-shows"]; save("check-round", CheckView(m: k))
      let hall = HallModel(pdf.map { [$0] } ?? []); hall.round = 3; hall.start = hall.now.addingTimeInterval(720); hall.late = 15
      save("hall-control", HallControl(m: hall, screens: 2)); save("hall", HallView(m: hall), 1280, 720)
      hall.start = hall.now.addingTimeInterval(41); save("hall-last-minute", HallView(m: hall), 1280, 720)
      hall.file = nil; hall.start = hall.now.addingTimeInterval(-60); save("hall-no-list", HallView(m: hall), 1024, 768)
      let s = SettingsModel(); s.version = "15.0.0.17"; s.status = "Tested on Mac"; s.previous = "15.0.0.16"; s.size = 1; save("settings", SettingsView(m: s))
    }
  }
  /// Checks the parts that touch files, in an empty folder. Used by GitHub's test Macs.
  static func selfTest(_ dir: URL) -> Bool {
    var ok = true; let fm = FileManager.default, src = dir.appendingPathComponent("data"), usb = dir.appendingPathComponent("usb")
    func want(_ name: String, _ v: Bool) { Swift.print((v ? "pass  " : "FAIL  ") + name); if !v { ok = false } }
    func put(_ n: String, _ text: String, age: Double = 60) { let u = src.appendingPathComponent(n); try? text.write(to: u, atomically: true, encoding: .utf8); try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -age)], ofItemAtPath: u.path) }
    try? fm.createDirectory(at: src, withIntermediateDirectories: true); try? fm.createDirectory(at: usb, withIntermediateDirectories: true)
    put("Open.TUNx", "now"); put("Open003.bak", "saved"); put("Open.TUNx_round_2.bak", "two", age: 90); put("Open_round_1.bak", "one", age: 120); put("Open Two001.bak", "other"); put("Open Two.TURx", "t2")
    let t = Files.tournaments(in: src).first { $0.name == "Open" }
    want("finds the three copies of a tournament", t?.copies.count == 3); want("reads the round", t?.copies.compactMap(\.round) == [2, 1])
    if let t = t, let c = t.copies.first(where: { $0.round == 2 }) {
      let a = try? Files.restore(c, of: t), b = try? Files.restore(c, of: t)
      want("opens a copy under a new name", a?.lastPathComponent == "Open (round 2).TUNx" && a.flatMap { try? String(contentsOf: $0, encoding: .utf8) } == "two")
      want("never replaces a file", b?.lastPathComponent == "Open (round 2) 2.TUNx" && (try? String(contentsOf: t.file, encoding: .utf8)) == "now")
    }
    put("List.xls..xls", "x"); put("Taken.xls..xls", "new"); put("Taken.xls", "old"); put("Fresh.xls..xls", "x", age: 0)
    Files.fixExcelNames(in: src)
    func has(_ n: String) -> Bool { fm.fileExists(atPath: src.appendingPathComponent(n).path) }
    want("repairs Excel names", has("List.xls") && !has("List.xls..xls")); want("leaves taken and new names alone", has("Taken.xls..xls") && has("Fresh.xls..xls"))
    let copies = usb.appendingPathComponent("Swiss-Manager copies/Open")
    for i in 0..<5 { put("Open.TUNx", "v\(i)", age: Double(100 - i * 10)); SecondCopy.update(from: src, to: usb, keep: 3) }
    let kept = ((try? fm.contentsOfDirectory(atPath: copies.path)) ?? []).sorted()
    want("keeps the newest second copies", kept.count == 3 && kept.last.flatMap { try? String(contentsOf: copies.appendingPathComponent($0), encoding: .utf8) } == "v4")
    SecondCopy.update(from: src, to: dir.appendingPathComponent("missing")); want("ignores an unplugged stick", !fm.fileExists(atPath: dir.appendingPathComponent("missing").path))
    want("takes the account name out", withoutUserName("\(NSHomeDirectory())/a C:\\users\\\(NSUserName())\\b") == "~/a C:\\users\\~\\b")
    if let blank = Optional(NSImage(size: NSSize(width: 595, height: 842), flipped: false, drawingHandler: { b in
      NSColor.white.setFill(); b.fill(); NSColor.black.setFill(); NSRect(x: 100, y: 700, width: 200, height: 50).fill(); return true
    })), let page = PDFPage(image: blank), case let book = PDFDocument(), case () = book.insert(page, at: 0), let png = picture(of: page, scale: 1), let rep = NSBitmapImageRep(data: png) {
      want("cuts the white margins off a picture", abs(rep.pixelsWide - 224) < 4 && abs(rep.pixelsHigh - 74) < 4)
    } else { want("makes a picture of a page", false) }
    // Coming back to the desktop with Swiss-Manager: (app, second, desktop changed at, Swiss-Manager visible)
    func comesBack(_ steps: [(Bool, Double, Double?, Bool)]) -> Bool {
      var p = Place(), last = false; p.activate(swiss: true, at: 0)
      for s in steps {
        p.activate(swiss: s.0, at: s.1)
        if let c = s.2 { if c - s.1 > Place.stay { p.settled(activatedAt: s.1, swissVisible: true) }; p.desktopChanged(at: c); last = p.shouldReturn(swissVisible: s.3) }
        else { p.settled(activatedAt: s.1, swissVisible: true) }
      }
      return last
    }
    want("comes back in front after a swipe", comesBack([(false, 10, 10, false), (false, 20, 20, true)]))
    want("comes back after a slow change of desktop", comesBack([(false, 10, 14.5, false), (false, 20, 20, true)]))
    want("leaves another app in front if it was in use", !comesBack([(false, 5, nil, true), (false, 10, 10, false), (false, 20, 20, true)]))
    want("leaves an app in front that was clicked in the Dock", !comesBack([(false, 10, 10, false), (false, 20, 20.8, true)]))
    let screen = CGRect(x: 0, y: 0, width: 1512, height: 982), main = CGRect(x: 0, y: 33, width: 1492, height: 859)
    func sees(_ swiss: CGRect, _ other: CGRect) -> Bool { KeepPlace.sees(swiss: 1, front: 2, windows: [(2, other), (1, swiss)], screens: [screen]) }
    want("sees Swiss-Manager beside another window", sees(main, CGRect(x: 200, y: 90, width: 1000, height: 700)))
    want("ignores a window on a desktop that slides away", !sees(main.offsetBy(dx: -3150, dy: 0), CGRect(x: 200, y: 90, width: 1000, height: 700)))
    want("never leaves an app in full screen", !sees(main, screen) && !sees(main, CGRect(x: 0, y: 33, width: 1512, height: 949)))
    want("reads the printers", CheckModel.printing(pdf: true, lpstat: "printer HP_Laser is idle.  enabled since x\nprinter B disabled since x -").fact == "PDF works. Printer: HP Laser and 1 more"
      && CheckModel.printing(pdf: true, lpstat: "printer B disabled since x -").good == false && CheckModel.printing(pdf: true, lpstat: "lpstat: No destinations added.").good == true && CheckModel.printing(pdf: false, lpstat: "").good == false)
    want("tells no internet from a silent website", CheckModel.website(false, online: false).button == "Open Wi-Fi" && CheckModel.website(false, online: true).button == nil && CheckModel.website(true, online: true).good == true)
    // Names in other alphabets, through every step that touches a file
    let world = dir.appendingPathComponent("Турнири"), stick = dir.appendingPathComponent("Копие"); try? fm.createDirectory(at: world, withIntermediateDirectories: true); try? fm.createDirectory(at: stick, withIntermediateDirectories: true)
    for (n, name) in ["Купа София", "Λευκός Πύργος", "Tọ́jú Adébáyọ̀", "上海公开赛"].enumerated() {
      let f = world.appendingPathComponent(name + ".TUNx"), b = world.appendingPathComponent(name + ".TUNx_round_2.bak")
      for u in [f, b] { try? "\(n)".write(to: u, atomically: true, encoding: .utf8); try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: u.path) }
    }
    SecondCopy.update(from: world, to: stick, keep: 3)
    let abroad = Files.tournaments(in: world)
    want("finds, copies and restores names in other alphabets", abroad.count == 4 && abroad.allSatisfy { t in t.copies.first?.round == 2 && ((try? fm.contentsOfDirectory(atPath: stick.appendingPathComponent("Swiss-Manager copies/\(t.name)").path))?.count == 1)
      && (try? Files.restore(t.copies[0], of: t))?.lastPathComponent == "\(t.name) (round 2).TUNx" })
    // Printing into a file, as a printer would get it
    func printed(_ page: NSSize, on paper: NSSize) -> NSSize? {
      let out = dir.appendingPathComponent("paper-\(UUID().uuidString).pdf"), info = NSPrintInfo.shared.copy() as! NSPrintInfo
      info.paperSize = paper; info.jobDisposition = .save; info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = out
      guard let op = PrintModel.operation(PrintModel.testPage(page), title: "Test", info: info) else { return nil }
      op.showsPrintPanel = false; op.showsProgressPanel = false
      return op.run() ? PDFDocument(url: out).flatMap { $0.pageCount == 1 ? $0.page(at: 0)?.bounds(for: .mediaBox).size : nil } : nil
    }
    let a4 = NSSize(width: 595, height: 842), letter = NSSize(width: 612, height: 792)
    func near(_ a: NSSize?, _ b: NSSize) -> Bool { a.map { abs(min($0.width, $0.height) - min(b.width, b.height)) < 2 && abs(max($0.width, $0.height) - max(b.width, b.height)) < 2 } ?? false }
    want("prints one page on A4 and on US Letter", near(printed(a4, on: a4), a4) && near(printed(a4, on: letter), letter) && near(printed(NSSize(width: 842, height: 595), on: a4), a4))
    let ten = Date(timeIntervalSince1970: 1_800_000_000)
    func words(_ left: Double, _ late: Int = 0) -> (head: String, big: String, small: String, last: Bool) { HallModel.words(round: 3, start: ten, late: late, now: ten.addingTimeInterval(-left)) }
    // All pages as pictures, in order, on a clipboard of our own
    let book = PDFDocument(); for n in 0..<12 { PrintModel.testPage(a4).page(at: 0).map { book.insert($0, at: n) } }
    let bookFile = dir.appendingPathComponent("Купа round 1 2027-01-02 10.00.00.pdf"); book.write(to: bookFile)
    let board = NSPasteboard(name: NSPasteboard.Name("smm-test-\(UUID().uuidString)")), print = PrintModel(bookFile)
    print.copyPictures(all: true, to: board)
    let pasted = (board.readObjects(forClasses: [NSURL.self]) as? [URL]) ?? []
    want("copies every page as a picture, in order", print.copied == 12 && pasted.count == 12 && pasted.map(\.lastPathComponent) == (1...12).map { String(format: "Купа round 1 %02d.png", $0) } && pasted.allSatisfy { NSImage(contentsOf: $0) != nil })
    print.turn(3); print.copyPictures(all: false, to: board)
    want("copies one page as a picture", print.copied == 1 && print.page == 3 && board.data(forType: .png) != nil)
    print.turn(1); want("says copied only for the page that was copied", print.copied == 0)
    board.releaseGlobally(); pasted.first.map { try? fm.removeItem(at: $0.deletingLastPathComponent()) }
    // The arbiter tools: finds the two files, shows them to the arbiter, and to the hall only after the button
    let saved = dir.appendingPathComponent("Exports/Turniere"); try? fm.createDirectory(at: saved, withIntermediateDirectories: true)
    func export(_ file: String, _ kind: String, _ event: String, _ rows: String, _ ago: Double) {
      let u = saved.appendingPathComponent(file); try? "<?xml version=\"1.0\"?>\n<\(kind)>\n <Tournament Key=\"0\" Name=\"\(event)\"/>\n\(rows)</\(kind)>".write(to: u, atomically: true, encoding: .utf8)
      try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -ago)], ofItemAtPath: u.path)
    }
    func game(_ round: Int, _ w: Int, _ b: Int) -> String { " <Result Round=\"\(round)\" PairingNo=\"1\" PlayerWhiteUniqueId=\"\(w)\" PlayerWhiteSNo=\"\(w)\" PlayerBlackUniqueId=\"\(b)\" PlayerBlackSNo=\"\(b)\" Res=\"\"/>\n" }
    export("Players.XML", "Players", "Lagos Open", " <Player PlayerUniqueId=\"1\" PlayerSno=\"1\" Lastname=\"Ọlájídé\" Firstname=\"Túndé\"/>\n <Player PlayerUniqueId=\"2\" PlayerSno=\"2\" Lastname=\"Иванов\" Firstname=\"Пётр\"/>\n", 90)
    export("Results.XML", "Results", "Lagos Open", game(1, 1, 2), 60); export("other.xml", "Players", "Another Open", "", 30); export("notes.xml", "Notes", "", "", 5)
    want("finds the two exported files of one tournament", Exports.newest(in: dir.appendingPathComponent("Exports")).map(\.file.lastPathComponent) == ["Players.XML", "Results.XML"])
    if let t = ToolsWindow(folder: dir.appendingPathComponent("Exports"), test: true) {
      want("the arbiter tools read the files by themselves", t.waits("document.getElementById('frame').textContent.includes('Ọlájídé') && document.getElementById('frame').textContent.includes('Иванов')", seconds: 15))
      t.web.evaluateJavaScript("document.getElementById('open').click()")
      let end = Date(timeIntervalSinceNow: 5); while t.hall == nil, Date() < end { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
      let screen = t.hall?.contentView as? WKWebView
      want("the hall waits for the button", screen.map { t.waits("document.getElementById('screen').textContent.includes('will appear here')", in: $0) } ?? false)
      t.web.evaluateJavaScript("document.getElementById('show').click()")
      want("the hall shows the round after the button", screen.map { t.waits("document.getElementById('screen').textContent.includes('Иванов')", in: $0) } ?? false)
      export("Results.XML", "Results", "Lagos Open", game(1, 1, 2) + game(2, 2, 1), 1)
      want("a new export is read by itself", t.waits("document.getElementById('round').value === '2'", seconds: 15))
      want("a new export does not reach the hall by itself", screen.map { t.waits("document.getElementById('screen').textContent.includes('Round1') && !document.getElementById('screen').textContent.includes('Round 2')", in: $0) } ?? false)
      // Helpers' phones: over the network, through the arbiter tools, into a file for Swiss-Manager
      func req(_ s: String) -> PhoneRequest.Read { PhoneRequest.read(Data(s.utf8)) }
      want("reads a request in pieces and refuses bad ones", req("POST /api/result HTTP/1.1\r\nHost: a\r\nX-Key: k\r\nContent-Length: 4\r\n\r\nab") == .more && req("POST /api/result HTTP/1.1\r\nHost: a\r\nX-Key: k\r\nContent-Length: 2\r\n\r\n{}") == .done(PhoneRequest(method: "POST", path: "/api/result", host: "a", key: "k", body: "{}"))
        && req("GET / HTTP/1.1\r\nContent-Length: 999999\r\n\r\n") == .bad && req("GET / HTTP/1.1\r\nContent-Length: -1\r\n\r\n") == .bad && req("DELETE / HTTP/1.1\r\n\r\n") == .bad && req(String(repeating: "x", count: 9000)) == .bad)
      want("only addresses inside the hall", ["192.168.1.5", "10.0.0.2", "172.20.10.3"].allSatisfy(PhoneDoor.isLocal) && !["8.8.8.8", "172.32.0.1", "169.254.1.1", "x"].contains(where: PhoneDoor.isLocal))
      t.web.evaluateJavaScript("document.getElementById('collectStart').click()")
      let wait = Date(timeIntervalSinceNow: 8); while (t.door?.port ?? 0) == 0, Date() < wait { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05)) }
      let at = "127.0.0.1:\(t.door?.port ?? 0)"
      func ask(_ path: String, _ body: [String: Any]? = nil, key: String = "", host: String? = nil) -> (Int, String) {
        var q = URLRequest(url: URL(string: "http://\(at)\(path)")!, timeoutInterval: 6), out: (Int, String)?
        if let b = body { q.httpMethod = "POST"; q.httpBody = try? JSONSerialization.data(withJSONObject: b) }
        if !key.isEmpty { q.setValue(key, forHTTPHeaderField: "X-Key") }; if let h = host { q.setValue(h, forHTTPHeaderField: "Host") }
        let s = URLSession(configuration: .ephemeral); s.dataTask(with: q) { d, r, _ in let x = ((r as? HTTPURLResponse)?.statusCode ?? 0, String(decoding: d ?? Data(), as: UTF8.self)); DispatchQueue.main.async { out = x } }.resume()
        while out == nil { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02)) }; return out!
      }
      func js(_ c: String) -> String { var v: String?; t.web.evaluateJavaScript(c) { x, _ in v = x as? String ?? "" }; while v == nil { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02)) }; return v! }
      want("a phone gets its page, and no other file", ask("/").1.contains("Help with the results") && ask("/index.html").0 == 404 && ask("/../index.html").0 == 404)
      want("another website is turned away", ask("/api/state", host: "evil.example:80").0 == 403)
      let secret = js("resultsDesk.s.code"), joined = (try? JSONSerialization.jsonObject(with: Data(ask("/api/join", ["code": secret, "name": "Ada"]).1.utf8))) as? [String: Any], k = joined?["key"] as? String ?? ""
      want("a phone waits for the arbiter", !k.isEmpty && ask("/api/state", key: k).1 == "{\"accepted\":false}" && ask("/api/result", ["round": 2, "board": 1, "result": "1-0"], key: k).0 == 403)
      _ = js("resultsDesk.accept(resultsDesk.s.devices[0].id); ''")
      want("a phone sends a result", ask("/api/state", key: k).1.contains("Иванов") && ask("/api/result", ["round": 2, "board": 1, "result": "1/2"], key: k).0 == 200)
      let made = saved.appendingPathComponent("Results for round 2, x.xml"); _ = js("window.webkit.messageHandlers.app.postMessage({ save:'Results for round 2, x.xml', text:Tools.xml(2, resultsDesk.games, resultsDesk.now.entries, {}).text }); ''")
      want("the file for Swiss-Manager is next to the exports", t.waits("document.getElementById('fileNote').textContent.includes('Results for round 2, x.xml')") && ((try? String(contentsOf: made, encoding: .utf8)) ?? "").contains("Round=\"2\" PlayerWhiteSNo=\"2\" PlayerBlackSNo=\"1\" Res=\"1/2\""))
      _ = js("document.getElementById('savePlayers').click(); ''"); let twenty = dir.appendingPathComponent("Exports/Practice tournament.trf")
      want("the practice players are saved for Swiss-Manager", t.waits("document.getElementById('playersNote').textContent.includes('Practice tournament.trf')") && ((try? String(contentsOf: twenty, encoding: .utf8)) ?? "").components(separatedBy: "\r\n001 ").count == 21)
      want("that file is not taken for an export", Exports.look(made) == nil)
      _ = js("document.getElementById('collectStop').click(); ''"); let off = Date(timeIntervalSinceNow: 3); while t.door != nil, Date() < off { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05)) }
      want("after Stop nobody can connect", t.door == nil && ask("/").0 == 0)
      t.closeHall(); want("the page knows that the hall window is closed", t.hall == nil && t.waits("hallIsClosed()")); t.close()
    } else { want("the arbiter tools are there", false) }
    // "Did it work?"
    typealias Ask = Worked.State
    func due(_ s: Ask, paired: Bool = true, listed: Bool = true, online: Bool = true, on v: Int = 27) -> Bool { Worked.due(s, paired: paired, listed: listed, online: online, macOS: v) }
    want("asks after pairing, a list and quitting", due(Ask()) && !due(Ask(), paired: false) && !due(Ask(), listed: false))
    want("stays quiet without a network, and asks next time", !due(Ask(), online: false) && due(Ask()))
    var later = Ask(); var times = 0; while due(later, listed: times == 0), times < 9 { later = Worked.shown(later, macOS: 27); times += 1 }
    want("asks three times at most", times == 3 && !due(later) && due(later, on: 28) && due(Worked.shown(later, macOS: 28), on: 28))
    let done = Worked.answered(Worked.shown(Ask(), macOS: 27), macOS: 27); want("never asks again after an answer, until a new macOS", !due(done) && due(done, on: 28))
    if let d = UserDefaults(suiteName: "smm-test-\(getpid())") { done.save(d); want("remembers the answer", Ask.load(d) == done); ["WorkedAnswered", "WorkedAsked", "WorkedMajor"].forEach(d.removeObject) }
    let day = dir.appendingPathComponent("Day"); try? fm.createDirectory(at: day, withIntermediateDirectories: true); let old = day.appendingPathComponent("Old.TUNx_round_1.bak"); try? "x".write(to: old, atomically: true, encoding: .utf8)
    Thread.sleep(forTimeInterval: 0.05); let opened = Date(); Thread.sleep(forTimeInterval: 0.05); try? "x".write(to: day.appendingPathComponent("Old002.bak"), atomically: true, encoding: .utf8)
    let before = Worked.paired(since: opened, in: day), copy = day.appendingPathComponent("Old_round_2.bak"); try? "x".write(to: copy, atomically: true, encoding: .utf8)
    try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -9000)], ofItemAtPath: copy.path)   // Windows keeps the date of the older save
    want("sees that a round was paired, and not only opened and saved", !before && Worked.paired(since: opened, in: day))
    want("names the Mac the way people do", Worked.friendly(product: "MacBook Air (13-inch, M2, 2022)", model: "Mac14,2", chip: "Apple M2") == "MacBook Air, M2" && Worked.friendly(product: nil, model: "MacBookPro16,1", chip: "Intel(R) Core(TM) i7") == "MacBook Pro, Intel" && Worked.friendly(product: nil, model: "Mac99,1", chip: "Apple M9 Pro") == "Mac, M9 Pro")
    let link = Worked.page(mac: "MacBook Air, M2", macOS: OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 1)).absoluteString
    want("the link holds the Mac and macOS, and nothing else", link == Project.site + "/report?kind=works&mac=MacBook%20Air,%20M2&macos=27.2"); Swift.print("      this Mac: \(Worked.mac)")
    want("counts down to the round", words(720).big == "12:00" && words(3725).big == "1:02:05" && words(59.4).big == "1:00" && words(59.4).last && !words(61).last && words(720).head == "Round 3 starts in"
      && words(0).big == "Started" && words(-90, 15).small.contains("Default time") && HallModel.words(round: 3, start: nil, late: 15, now: ten).big == "3")
    want("reads charger and space", CheckModel.power("-InternalBattery-0 63%; discharging; 3:10", free: 9_000_000_000).fact == "On battery, 63%. Plug in your charger."
      && CheckModel.power("Now drawing from 'AC Power'", free: 9_000_000_000).fact == "Plugged in, 9 GB free" && CheckModel.power("100%; charged", free: 2_000_000_000).good == false)
    want("compares versions", isNewer("15.0.0.100", than: "15.0.0.17") && !isNewer("1.0.0", than: "1.0.0"))
    if dir.path.contains("printing") || CommandLine.arguments.count > 3 { want("prints a test page", CheckModel.printTest()) }
    return ok
  }
}
