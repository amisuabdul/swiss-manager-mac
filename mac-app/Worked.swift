import IOKit
import Network
import SwiftUI

/// "Did it work?": one question after an arbiter has paired a round, made a list and quit Swiss-Manager.
/// The app counts and sends nothing. An answer only opens the report page, with the Mac and macOS filled in.
enum Worked {
  struct State: Equatable {
    var answered = 0, asked = 0, major = 0   // `answered` and `major` are main versions of macOS, such as 27
    static func load(_ d: UserDefaults = .standard) -> State { State(answered: d.integer(forKey: "WorkedAnswered"), asked: d.integer(forKey: "WorkedAsked"), major: d.integer(forKey: "WorkedMajor")) }
    func save(_ d: UserDefaults = .standard) { d.set(answered, forKey: "WorkedAnswered"); d.set(asked, forKey: "WorkedAsked"); d.set(major, forKey: "WorkedMajor") }
  }
  static var macOS: Int { ProcessInfo.processInfo.operatingSystemVersion.majorVersion }

  /// Should it ask now? Three times at most, never again after an answer, and from the beginning on a new main version of macOS.
  static func due(_ s: State, paired: Bool, listed: Bool, online: Bool, macOS: Int = macOS) -> Bool {
    let asked = s.major == macOS ? s.asked : 0
    return paired && online && s.answered != macOS && asked < 3 && (listed || asked > 0)
  }
  /// Counted when the window opens, so that closing it is the same as "Not now".
  static func shown(_ s: State, macOS: Int = macOS) -> State { State(answered: s.answered, asked: s.major == macOS ? s.asked + 1 : 1, major: macOS) }
  static func answered(_ s: State, macOS: Int = macOS) -> State { State(answered: macOS, asked: s.asked, major: macOS) }

  /// Was a round paired after this moment? Swiss-Manager then writes "Name_round_3.bak". The copy can keep the
  /// date of an older save, so this looks at when the file itself was put there.
  static func paired(since start: Date, in folder: URL = Paths.data) -> Bool {
    Files.all(in: folder).contains { f in
      f.pathExtension.lowercased() == "bak" && f.lastPathComponent.range(of: "_round_[0-9]+\\.bak$", options: [.regularExpression, .caseInsensitive]) != nil
        && ((try? f.resourceValues(forKeys: [.attributeModificationDateKey]))?.attributeModificationDate ?? .distantPast) > start
    }
  }
  static func listed(since start: Date, in folder: URL = Paths.printed) -> Bool {
    Files.all(in: folder).contains { $0.pathExtension.lowercased() == "pdf" && modified($0) > start }
  }

  // MARK: This Mac

  /// "MacBook Air, M2" and not "Mac14,2".
  static func friendly(product: String?, model: String, chip: String) -> String {
    let known = [("MacBookPro", "MacBook Pro"), ("MacBookAir", "MacBook Air"), ("MacBook", "MacBook"), ("Macmini", "Mac mini"), ("iMac", "iMac"), ("MacPro", "Mac Pro")]
    let name = product.map { String($0.prefix { $0 != "(" }).trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)) }.flatMap { $0.isEmpty ? nil : $0 }
    return (name ?? known.first { model.hasPrefix($0.0) }?.1 ?? "Mac") + ", " + (chip.hasPrefix("Apple ") ? String(chip.dropFirst(6)) : "Intel")
  }
  static var mac: String {
    let product = IORegistryEntryFromPath(0, "IODeviceTree:/product")
    defer { if product != 0 { IOObjectRelease(product) } }
    let data = product == 0 ? nil : IORegistryEntryCreateCFProperty(product, "product-name" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data
    return friendly(product: data.map { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }, model: sysctl("hw.model"), chip: sysctl("machdep.cpu.brand_string"))
  }
  /// The report page. The address holds the Mac and the version of macOS, and nothing else.
  static func page(mac: String = mac, macOS v: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> URL {
    var c = URLComponents(string: Project.site + "/report")!
    c.queryItems = [URLQueryItem(name: "kind", value: "works"), URLQueryItem(name: "mac", value: mac), URLQueryItem(name: "macos", value: "\(v.majorVersion).\(v.minorVersion)")]
    return c.url!
  }
  static func open() { answered(.load()).save(); NSWorkspace.shared.open(page()) }

  /// Is there a network? macOS knows this already, so nothing is sent to find out.
  static let network: NWPathMonitor = { let m = NWPathMonitor(); m.start(queue: .global(qos: .utility)); return m }()
}

struct WorkedView: View {
  static let size = NSSize(width: 560, height: 272)
  var worked = {}, wrong = {}, later = {}
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: 20) {
        PieceView(piece: .queen, size: 54).padding(7).background(Look.mark).cornerRadius(6).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 10) {
          Title("Did Swiss-Manager work on this Mac?", size: 23)
          Note("Arbiters with the same Mac want to know before they trust it. Your answer opens a page in your browser. Nothing is sent until you press Send there.")
        }
      }
      Spacer()
      HStack(spacing: 12) {
        Button("Not now", action: later).buttonStyle(QuietButton())
        Spacer()
        Button("Something went wrong", action: wrong).buttonStyle(QuietButton())
        Button("It worked", action: worked).buttonStyle(MainButton()).keyboardShortcut(.defaultAction)
      }
    }.padding(EdgeInsets(top: 46, leading: 28, bottom: 26, trailing: 28)).frame(width: Self.size.width, height: Self.size.height)
  }
}
