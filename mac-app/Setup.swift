// Swiss-Manager Setup: one window from start to finish. install.sh does the work;
// this app shows its progress and passes on the user's answers.
// Part of Swiss-Manager for Mac, made by Amisu Abdulsemiu Omotoyosi. Licence: AGPL-3.0-or-later, see NOTICE.md.
import AppKit
import SwiftUI

enum Screen: Equatable {
  case welcome, rosetta, working, handoff, ready, again, untested(String), offline, space, open, failed(String), remove, removed
}

final class Model: ObservableObject {
  @Published var screen = Screen.welcome
  @Published var rank = 2            // the pawn's square on the e-file
  @Published var percent = -1        // -1: unknown
  @Published var have = 0           // megabytes
  @Published var total = 0
  @Published var canCancel = false
  @Published var stopping = false
  @Published var rosettaHere = false
  @Published var purge = false
  @Published var note = ""           // extra line on the ready screen
  var installed = ""
  private var process: Process?, input: FileHandle?, buffer = Data()

  var running: Bool { process?.isRunning == true }

  func start(_ options: [String] = []) {
    guard !running, let script = Bundle.main.url(forResource: "install", withExtension: "sh") else { return }
    let p = Process(), out = Pipe(), into = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/bash")
    p.arguments = [script.path, "--ui"] + options
    p.standardOutput = out; p.standardInput = into; p.standardError = FileHandle.nullDevice
    // The screen changes with the first line from install.sh.
    percent = -1; have = 0; total = 0; canCancel = false; stopping = false; note = ""; buffer = Data()
    out.fileHandleForReading.readabilityHandler = { [weak self] h in
      let data = h.availableData
      DispatchQueue.main.async { if data.isEmpty { h.readabilityHandler = nil } else { self?.receive(data) } }
    }
    p.terminationHandler = { [weak self] _ in
      // A moment for the last lines to arrive.
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self?.finished() }
    }
    do { try p.run() } catch { screen = .failed("Setup could not start."); return }
    process = p; input = into.fileHandleForWriting
  }
  private func receive(_ data: Data) {
    buffer.append(data)
    while let end = buffer.firstIndex(of: 10) {
      let line = String(decoding: buffer[buffer.startIndex..<end], as: UTF8.self)
      buffer.removeSubrange(buffer.startIndex...end)
      handle(line)
    }
  }
  func handle(_ line: String) {
    let words = line.split(separator: " ", maxSplits: 1).map(String.init), rest = words.count > 1 ? words[1] : ""
    switch words.first ?? "" {
    case "step":
      percent = -1; have = 0; total = 0
      screen = .working
      rank = ["rosetta": 3, "wine": 4, "windows": 5, "swiss": 6, "installer": 7][rest] ?? rank
    case "here": rosettaHere = true
    case "cancel": canCancel = rest == "1"
    case "percent": percent = Int(rest) ?? -1
    case "bytes":
      let n = rest.split(separator: " ").compactMap { Int($0) }
      if n.count == 2, n[1] > 0 { have = n[0] / 1_000_000; total = n[1] / 1_000_000; percent = min(100, n[0] * 100 / n[1]) }
    case "note": note = rest
    case "ask":
      let q = rest.split(separator: " ", maxSplits: 1).map(String.init)
      switch q.first ?? "" {
      case "rosetta": rank = 3; screen = .rosetta
      case "untested": screen = .untested(q.count > 1 ? q[1] : "")
      case "installer": rank = 7; screen = .handoff
      case "offline": screen = .offline
      case "space": screen = .space
      case "open": screen = .open
      default: answer(false)
      }
    case "error": screen = .failed(rest)
    case "ready": rank = 8; percent = 100; screen = .ready
    default: break
    }
  }
  private func finished() {
    process = nil; input = nil
    switch screen {
    case .ready, .failed: break
    default: if stopping { reset() } else { screen = .failed("Setup stopped unexpectedly.") }
    }
  }
  func reset() {
    stopping = false
    if Paths.exe != nil { screen = .again; rank = 8 } else { screen = .welcome; rank = 2 }
  }
  func answer(_ yes: Bool) {
    if yes { screen = .working; percent = -1 } else { stopping = true }
    try? input?.write(contentsOf: Data((yes ? "yes\n" : "cancel\n").utf8))
  }
  func cancel() {
    guard canCancel, running else { return }
    stopping = true; canCancel = false
    process?.terminate()   // install.sh tidies up and stops
  }
  func remove() {
    guard let script = Bundle.main.url(forResource: "uninstall", withExtension: "sh") else { return }
    screen = .working; stopping = true
    let options = [script.path, purge ? "--purge" : "--keep-licence"]
    DispatchQueue.global().async {
      let r = run("/bin/bash", options, seconds: 300)
      DispatchQueue.main.async {
        self.stopping = false
        if r.code == 0 { self.rank = 2; self.screen = .removed }
        else if r.code == 3 { self.screen = .failed("Swiss-Manager is open. Save your tournament and quit it, then try again.") }
        else { self.screen = .failed("Some parts could not be removed.") }
      }
    }
  }
}

// MARK: - Views

struct Board: View {
  @ObservedObject var m: Model
  let sq: CGFloat = 65
  var blocked: Bool { m.screen == .offline || m.screen == .space }
  var body: some View {
    ZStack(alignment: .topLeading) {
      ForEach(0..<24, id: \.self) { i in
        let row = i / 3, col = i % 3
        Rectangle().fill((row + col) % 2 == 0 ? Look.dark : Look.light).frame(width: sq, height: sq).offset(x: CGFloat(col) * sq, y: CGFloat(row) * sq)
      }
      ZStack { Look.mark; PieceView(piece: m.rank == 8 ? .queen : .pawn, size: 57) }
        .frame(width: sq, height: sq).offset(x: sq, y: CGFloat(8 - m.rank) * sq)
        .animation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .timingCurve(0.3, 0.8, 0.3, 1, duration: 0.55), value: m.rank)
      if blocked { PieceView(piece: .blackPawn, size: 57).frame(width: sq, height: sq).offset(x: sq, y: CGFloat(7 - m.rank) * sq) }
      ForEach(1..<9, id: \.self) { n in
        Text(String(n)).font(.system(size: 11, weight: .semibold)).foregroundColor(n % 2 == 0 ? Look.light : Look.dark)
          .offset(x: 5, y: CGFloat(8 - n) * sq + 48)
      }
      ForEach(0..<3, id: \.self) { i in
        Text(["d", "e", "f"][i]).font(.system(size: 11, weight: .semibold)).foregroundColor(i == 1 ? Look.light : Look.dark)
          .offset(x: CGFloat(i) * sq + 54, y: 503)
      }
    }
    .frame(width: 195, height: 520, alignment: .topLeading).clipped()
    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isImage)
    .accessibilityLabel(label)
  }
  var label: String {
    let names = [3: "Rosetta", 4: "Wine", 5: "Windows settings", 6: "Swiss-Manager", 7: "Installing"]
    if m.rank == 8 { return "Chessboard: the pawn has reached e8 and become a queen" }
    if blocked { return "Chessboard: the pawn on e\(m.rank) is blocked" }
    return names[m.rank].map { "Step \(m.rank - 2) of 5: \($0)" } ?? "Chessboard: the pawn is on e\(m.rank)"
  }
}

struct Facts: View {
  let rows: [(String, String)], width: CGFloat
  var body: some View {
    VStack(spacing: 0) {
      ForEach(0..<rows.count, id: \.self) { i in
        VStack(spacing: 0) {
          Look.line.frame(height: 1)
          HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(rows[i].0).fontWeight(.semibold).frame(width: width, alignment: .leading)
            Text(rows[i].1).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0)
          }.font(.system(size: 14)).foregroundColor(Look.ink).padding(.vertical, 11)
        }.accessibilityElement(children: .combine)
      }
    }
  }
}

struct Steps: View {
  @ObservedObject var m: Model
  let stopped: Bool
  var body: some View {
    VStack(spacing: 0) {
      ForEach(3..<8, id: \.self) { r in
        let now = r == m.rank, done = r < m.rank
        VStack(spacing: 0) {
          Look.line.frame(height: 1)
          HStack(spacing: 12) {
            Text("e\(r)").padding(.horizontal, 7).padding(.vertical, 1).foregroundColor(now ? Look.pieceInk : done ? Look.ink : Look.soft)
              .background(RoundedRectangle(cornerRadius: 4).fill(now ? Look.mark : .clear)).frame(width: 34, alignment: .leading)
            Text(["Rosetta", "Wine", "Windows settings", "Swiss-Manager", "Installing Swiss-Manager"][r - 3])
            Spacer()
            Text(now ? (stopped ? "Stopped" : "Now") : !done ? "" : r == 3 && m.rosettaHere ? "Already here" : "Done")
          }.font(.system(size: 14, weight: now ? .semibold : .regular)).foregroundColor(done || now ? Look.ink : Look.soft).frame(height: 34)
        }.accessibilityElement(children: .combine)
      }
    }
  }
}

struct Bar: View {
  @ObservedObject var m: Model
  let stopped: Bool
  var body: some View {
    VStack(spacing: 10) {
      ZStack(alignment: .leading) {
        RoundedRectangle(cornerRadius: 5).fill(Look.line)
        RoundedRectangle(cornerRadius: 5).fill(stopped ? Look.soft : Look.go).frame(width: 475 * CGFloat(max(0, m.percent)) / 100)
      }.frame(height: 10).clipped()
      HStack {
        Text(m.total > 0 ? "\(m.have) of \(m.total) MB" + (stopped ? " saved" : "") : m.stopping ? "Stopping..." : m.percent < 0 && !stopped ? "Working..." : " ")
        Spacer()
        Text(m.percent >= 0 ? "\(m.percent)%" : " ").fontWeight(.semibold)
      }.font(.system(size: 14).monospacedDigit()).foregroundColor(Look.ink)
    }
    .accessibilityElement(children: .ignore).accessibilityLabel("Progress").accessibilityValue(m.percent >= 0 ? "\(m.percent) percent" : "Working")
  }
}

struct Content: View {
  @ObservedObject var m: Model
  var body: some View {
    HStack(spacing: 0) {
      Board(m: m)
      page.padding(EdgeInsets(top: 54, leading: 46, bottom: 26, trailing: 44)).frame(width: 565, height: 520, alignment: .topLeading)
    }
  }
  func layout<A: View, B: View>(_ title: String, _ text: String, @ViewBuilder middle: () -> A, @ViewBuilder buttons: () -> B) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Title(title)
      Note(text).padding(.top, 14)
      middle()
      Spacer(minLength: 8)
      HStack(spacing: 10) { buttons() }
    }
  }
  func hint(_ text: String) -> some View { Group { Note(text, size: 12.5); Spacer(minLength: 10) } }
  func yes(_ title: String, _ action: @escaping () -> Void) -> some View {
    Button(title, action: action).buttonStyle(MainButton()).keyboardShortcut(.defaultAction).fixedSize()
  }
  func no(_ title: String, _ action: @escaping () -> Void) -> some View {
    Button(title, action: action).buttonStyle(QuietButton()).keyboardShortcut(.cancelAction).fixedSize()
  }
  func choice(_ name: String, _ text: String, main: Bool = false, _ action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 16) { Text(name).font(.system(size: 15, weight: .semibold)).frame(width: 66, alignment: .leading); Text(text).font(.system(size: 14)) }
    }.buttonStyle(ChoiceButton(main: main))
  }
  @ViewBuilder var page: some View {
    switch m.screen {
    case .welcome:
      layout("Set up Swiss-Manager\non this Mac", "Setup gets Swiss-Manager from its author's website and makes it run here without Windows. You can keep using your Mac while it works.") {
        Facts(rows: [("Download", "About 200 MB"), ("Free space", "About 3 GB"), ("Licence", "Free demo, or your own installation code")], width: 112).padding(.top, 22)
      } buttons: {
        VStack(alignment: .leading, spacing: 2) {
          Text("Made by \(Project.author)").font(.system(size: 12.5, weight: .semibold)).foregroundColor(Look.ink)
          Note("Open source, made by \(Project.author). Swiss-Manager's author has agreed to it, but he doesn't make or support it.", size: 12.5)
        }
        Spacer(minLength: 10)
        yes("Start setup") { m.start() }
      }
    case .rosetta:
      layout("First, Apple's Rosetta", "Rosetta lets newer Macs run software made for Intel chips. Swiss-Manager needs it, and it isn't on this Mac yet.") {
        Facts(rows: [("Made by", "Apple"), ("Price", "Free"), ("Licence", "You need to accept it.")], width: 112).padding(.top, 26)
        Button("Read it on apple.com") { NSWorkspace.shared.open(URL(string: "https://www.apple.com/legal/sla/")!) }
          .buttonStyle(PlainButtonStyle()).font(.system(size: 14, weight: .semibold)).foregroundColor(Look.go).padding(.leading, 112)
      } buttons: {
        hint("Setup stops if you cancel"); no("Cancel") { m.answer(false) }; yes("Agree and install") { m.answer(true) }
      }
    case .working:
      let jobs: [Int: (String, String)] = [
        3: ("Installing Rosetta", "Rosetta comes straight from Apple. This takes a minute or two."),
        4: ("Downloading Wine", "Wine is the free program that lets Windows software run on a Mac. If your internet drops, Setup carries on from where it stopped."),
        5: ("Getting the Windows side ready", "Setup is adding a PDF printer and a folder for your tournaments."),
        6: ("Downloading Swiss-Manager", "This is the original program, straight from swiss-manager.at."),
        7: ("Installing Swiss-Manager", "Almost done. Swiss-Manager's own installer is working in the background.")]
      let job = jobs[m.rank] ?? ("Removing Swiss-Manager", "Your tournaments stay where they are.")
      layout(job.0, job.1) {
        Bar(m: m, stopped: false).padding(.top, 24)
        if m.rank < 8 { Steps(m: m, stopped: false).padding(.top, 20) }
      } buttons: {
        hint("You can keep using your Mac"); no("Cancel") { m.cancel() }.disabled(!m.canCancel).opacity(m.canCancel ? 1 : 0.4)
      }
    case .handoff:
      layout("Swiss-Manager's own installer opens next", "It looks different because it's a Windows program. Click Next each time, and keep the folder it suggests.") {
        Sketch().frame(maxWidth: .infinity).padding(.top, 24)
      } buttons: { hint("This is the last step"); yes("Open the installer") { m.answer(true) } }
    case .ready:
      layout("Swiss-Manager is ready", m.note.isEmpty ? "You'll find it in Applications, like any other app." : m.note) {
        Facts(rows: [("Tournaments", "Saved in the Swiss-Manager folder in your home folder"), ("Printing", "Makes a PDF that you can print or share"),
                     ("Installation code", "In Swiss-Manager, open Other, then Install"), ("Extras", "Click the pawn at the top of your screen")], width: 138).padding(.top, 24)
      } buttons: {
        if let tip = URL(string: Project.tip) {
          Button { NSWorkspace.shared.open(tip) } label: { Text("Leave a tip").underline().font(.system(size: 12.5)).foregroundColor(Look.soft) }.buttonStyle(.plain).fixedSize()
        }
        Spacer()
        Button("Show my tournaments") { NSWorkspace.shared.open(Paths.data) }.buttonStyle(QuietButton()).fixedSize()
        yes("Open Swiss-Manager") { openSwissManager() }
      }
    case .again:
      layout("Swiss-Manager is already on this Mac", (m.installed.isEmpty ? "" : "Version \(m.installed). ") + "Your tournaments stay safe whatever you choose.") {
        VStack(spacing: 10) {
          choice("Update", "Get the latest version from swiss-manager.at", main: true) { m.start(["--update"]) }.keyboardShortcut(.defaultAction)
          choice("Repair", "Check everything and fix what's missing") { m.start() }
          choice("Remove", "Take it off this Mac and keep your tournaments") { m.screen = .remove }
        }.padding(.top, 22)
      } buttons: { hint("Setup \(Project.version), made by \(Project.author)") }
    case .untested(let version):
      layout("This version is newer than the one we tested", "It will probably work, but don't try it right before a tournament.") {
        if !version.isEmpty { Facts(rows: [("Version", version)], width: 112).padding(.top, 26) }
      } buttons: { Spacer(); no("Cancel") { m.answer(false) }; yes("Install anyway") { m.answer(true) } }
    case .offline:
      layout("The download stopped", "Your internet connection dropped. Check it, then carry on from where Setup stopped.") {
        Bar(m: m, stopped: true).padding(.top, 26); Steps(m: m, stopped: true).padding(.top, 20)
      } buttons: { Spacer(); no("Quit Setup") { m.answer(false) }; yes("Carry on") { m.answer(true) } }
    case .space:
      layout("Not enough free space", "Setup needs about 3 GB. Free up some space, then carry on.") {
        Steps(m: m, stopped: true).padding(.top, 26)
      } buttons: { Spacer(); no("Quit Setup") { m.answer(false) }; yes("Carry on") { m.answer(true) } }
    case .open:
      layout("Quit Swiss-Manager first", "Save your tournament and quit Swiss-Manager, then carry on.") {} buttons: {
        Spacer(); no("Quit Setup") { m.answer(false) }; yes("Carry on") { m.answer(true) }
      }
    case .failed(let text):
      layout("Setup could not finish", text) {
        Note("Your tournaments are not affected. Try again, and if it keeps happening, report it so that it can be fixed.").padding(.top, 14)
      } buttons: {
        Button("Report a problem") { Report.start() }.buttonStyle(QuietButton()).fixedSize()
        Spacer(); no("Quit Setup") { NSApp.terminate(nil) }; yes("Try again") { m.reset() }
      }
    case .remove:
      layout("Remove Swiss-Manager from this Mac?", "Your tournaments and printed lists stay in the Swiss-Manager folder in your home folder.") {
        Toggle(isOn: $m.purge) {
          VStack(alignment: .leading, spacing: 3) {
            Text("Also delete my licence activation and settings").font(.system(size: 14, weight: .semibold)).foregroundColor(Look.ink)
            Note("You would have to enter your installation code again. This can't be undone.", size: 13)
          }.padding(.leading, 6)
        }.toggleStyle(CheckboxToggleStyle()).padding(.top, 26)
      } buttons: { Spacer(); no("Cancel") { m.reset() }; Button("Remove") { m.remove() }.buttonStyle(MainButton()).fixedSize() }
    case .removed:
      layout("Swiss-Manager is removed", m.purge ? "Your tournaments are still in the Swiss-Manager folder in your home folder." : "Your tournaments are still in the Swiss-Manager folder. Your licence activation is kept too, in case you come back.") {} buttons: {
        Spacer(); yes("Quit Setup") { NSApp.terminate(nil) }
      }
    }
  }
  func openSwissManager() {
    for folder in [Paths.apps, Paths.home.path + "/Applications"] {
      let app = URL(fileURLWithPath: folder + "/Swiss-Manager.app")
      if FileManager.default.fileExists(atPath: app.path) { NSWorkspace.shared.open(app); break }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { NSApp.terminate(nil) }
  }
}

/// What the Windows installer looks like, for the rare case that it is needed.
struct Sketch: View {
  func key(_ t: String, _ main: Bool = false) -> some View {
    Text(t).fontWeight(main ? .semibold : .regular).padding(.horizontal, 14).padding(.vertical, 3)
      .background(Rectangle().fill(main ? Color.white : Color(NSColor(hex: 0xE1E1E1)))).overlay(Rectangle().stroke(Color(NSColor(hex: main ? 0x1C1C1C : 0xADADAD))))
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("SwissManagerUniCode").padding(.horizontal, 10).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading).background(Color.white)
      VStack(alignment: .leading, spacing: 7) {
        Rectangle().fill(Color(NSColor(hex: 0xC9CDCB))).frame(width: 220, height: 6); Rectangle().fill(Color(NSColor(hex: 0xC9CDCB))).frame(width: 170, height: 6)
        HStack(spacing: 10) { Spacer(); key("Back"); key("Next", true).padding(5).background(Look.mark); key("Cancel") }.padding(.top, 14)
      }.padding(12)
    }
    .font(.system(size: 12)).foregroundColor(Color(NSColor(hex: 0x1C1C1C))).frame(width: 330).background(Color(NSColor(hex: 0xF0F0F0)))
    .clipShape(RoundedRectangle(cornerRadius: 4)).overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(NSColor(hex: 0x8D9791))))
    .accessibilityElement(children: .ignore).accessibilityLabel("Sketch of the installer window with its Next button marked")
  }
}

// MARK: - App

final class SetupApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
  let model = Model()
  var window: NSWindow!

  func applicationDidFinishLaunching(_ n: Notification) {
    NSApp.mainMenu = standardMenu("Swiss-Manager Setup")
    model.installed = Paths.exe.flatMap(programVersion) ?? ""
    model.reset()
    window = makeWindow("Swiss-Manager Setup", Content(m: model))
    window.delegate = self
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    DispatchQueue.global().async { self.keepCopy() }
    checkForNewerSetup()
  }
  /// Keeps a copy in Applications, so that Update, Repair and Remove are there
  /// later. Only this copy loses the "downloaded" mark: the user has just approved
  /// this same app.
  func keepCopy() {
    let fm = FileManager.default, me = Bundle.main.bundleURL
    let folder = fm.isWritableFile(atPath: Paths.apps) ? URL(fileURLWithPath: Paths.apps) : Paths.home.appendingPathComponent("Applications")
    let target = folder.appendingPathComponent("Swiss-Manager Setup.app"), new = folder.appendingPathComponent(".Swiss-Manager Setup.new")
    guard me.pathExtension == "app", me.standardizedFileURL != target.standardizedFileURL else { return }
    if let theirs = Bundle(url: target)?.object(forInfoDictionaryKey: "SMMVersion") as? String, isNewer(theirs, than: Project.version) { return }
    try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
    try? fm.removeItem(at: new)
    guard (try? fm.copyItem(at: me, to: new)) != nil else { return }
    _ = run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", new.path])
    if fm.fileExists(atPath: target.path), (try? fm.removeItem(at: target)) == nil {
      // The first test version was installed by a package and belongs to the system.
      _ = run("/usr/bin/osascript", ["-e", "do shell script \"rm -rf '\(target.path)'\" with prompt \"Swiss-Manager Setup wants to replace its older version.\" with administrator privileges"], seconds: 120)
    }
    if (try? fm.moveItem(at: new, to: target)) == nil { try? fm.removeItem(at: new) }
  }
  func checkForNewerSetup() {
    Versions.latest { list in
      guard let list = list, isNewer(list.setup, than: Project.version), !self.model.running else { return }
      if alert("A newer Setup is available", "This is version \(Project.version). Version \(list.setup) is on the project page.", ["Get it", "Not now"]) == 0 {
        NSWorkspace.shared.open(URL(string: Project.site + "/docs/start/install")!)
      }
    }
  }
  func mayQuit() -> Bool {
    guard model.running else { return true }
    switch model.screen {
    case .working:
      if !model.canCancel { alert("Setup is in the middle of a step", "This takes a moment. Then you can cancel or quit."); return false }
      model.cancel()
    default: model.answer(false)
    }
    return true
  }
  func windowShouldClose(_ sender: NSWindow) -> Bool { if mayQuit() { NSApp.terminate(nil) }; return false }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { mayQuit() ? .terminateNow : .terminateCancel }
}

@main enum Main {
  static func main() {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    if let i = CommandLine.arguments.firstIndex(of: "--snapshots"), CommandLine.arguments.count > i + 1 {
      snapshots(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])); return
    }
    let delegate = SetupApp()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
  static func snapshots(to folder: URL) {
    let scenes: [(String, Screen, Int)] = [
      ("1-start-e2", .welcome, 2), ("2-rosetta-e3", .rosetta, 3), ("3-wine-e4", .working, 4), ("4-windows-settings-e5", .working, 5), ("5-swiss-manager-e6", .working, 6),
      ("6-installing-e7", .working, 7), ("6-installer-e7", .handoff, 7), ("7-ready-e8", .ready, 8), ("already-installed", .again, 8), ("internet-dropped", .offline, 4),
      ("no-space", .space, 4), ("untested", .untested("15.0.0.18"), 6), ("open", .open, 4), ("failed", .failed("The Swiss-Manager installer did not finish."), 7), ("remove", .remove, 8), ("removed", .removed, 2)]
    for (name, screen, rank) in scenes {
      let m = Model()
      m.screen = screen; m.rank = rank; m.installed = "15.0.0.17"; m.rosettaHere = true; m.canCancel = rank != 7
      if rank == 4 { m.have = 85; m.total = 184; m.percent = 46 }
      if rank == 5 { m.percent = 60 }
      if rank == 6 { m.have = 9; m.total = 16; m.percent = 56 }
      snapshot(Content(m: m), dark: false, to: folder.appendingPathComponent(name + ".png"))
      snapshot(Content(m: m), dark: true, to: folder.appendingPathComponent("dark-" + name + ".png"))
    }
  }
}
