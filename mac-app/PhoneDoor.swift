// The door for helpers' phones: a very small web server in the hall's own network.
// It only gives out one page and carries results to the arbiter tools, which decide.
// Part of Swiss-Manager for Mac, made by Amisu Abdulsemiu Omotoyosi. Licence: AGPL-3.0-or-later, see NOTICE.md.
import Foundation
import Network

/// One request, once all of it has arrived.
struct PhoneRequest: Equatable {
  var method = "", path = "", host = "", key = "", body = ""
  enum Read: Equatable { case more, bad, done(PhoneRequest) }
  static func read(_ d: Data) -> Read {
    guard let end = d.range(of: Data("\r\n\r\n".utf8)) else { return d.count > 8192 ? .bad : .more }
    guard end.lowerBound - d.startIndex <= 8192, let head = String(data: d[d.startIndex..<end.lowerBound], encoding: .utf8) else { return .bad }
    let lines = head.components(separatedBy: "\r\n"), first = lines[0].components(separatedBy: " ")
    guard first.count == 3, first[2].hasPrefix("HTTP/1."), ["GET", "POST"].contains(first[0]), first[1].hasPrefix("/") else { return .bad }
    var r = PhoneRequest(method: first[0], path: first[1].components(separatedBy: "?")[0]), length = 0
    for l in lines.dropFirst() {
      guard let c = l.firstIndex(of: ":") else { return .bad }
      let v = l[l.index(after: c)...].trimmingCharacters(in: .whitespaces)
      switch l[..<c].lowercased() {
      case "host": r.host = v
      case "x-key": r.key = v
      case "transfer-encoding": return .bad
      case "content-length": guard let n = Int(v), (0...4096).contains(n) else { return .bad }; length = n
      default: break
      }
    }
    let body = d[end.upperBound...]
    guard body.count >= length else { return .more }
    guard let text = String(data: body.prefix(length), encoding: .utf8) else { return .bad }
    r.body = text; return .done(r)
  }
}

final class PhoneDoor {
  typealias Answer = (PhoneRequest, @escaping (Int, String) -> Void) -> Void
  private let page: Data, answer: Answer, changed: (String?, String?) -> Void
  private var listener: NWListener?, open: [ObjectIdentifier: NWConnection] = [:], awake: NSObjectProtocol?, timer: Timer?, shown: String?
  private(set) var port: UInt16 = 0
  /// answer: asks the arbiter tools. changed: the address for the phones, or why there is none.
  init?(page: URL, answer: @escaping Answer, changed: @escaping (String?, String?) -> Void) {
    guard let d = try? Data(contentsOf: page) else { return nil }
    self.page = d; self.answer = answer; self.changed = changed
  }
  /// The addresses of this Mac in the hall's network: Wi-Fi, cable or its own hotspot. Never the internet.
  static func addresses() -> [String] {
    var first: UnsafeMutablePointer<ifaddrs>?; guard getifaddrs(&first) == 0 else { return [] }; defer { freeifaddrs(first) }
    var out: [(String, String)] = []
    for p in sequence(first: first, next: { $0?.pointee.ifa_next }) {
      guard let i = p?.pointee, let a = i.ifa_addr, a.pointee.sa_family == UInt8(AF_INET), i.ifa_flags & UInt32(IFF_UP) != 0 else { continue }
      let name = String(cString: i.ifa_name); guard name.hasPrefix("en") || name.hasPrefix("bridge") else { continue }
      var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
      if getnameinfo(a, socklen_t(a.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 { out.append((name, String(cString: host))) }
    }
    return out.filter { isLocal($0.1) }.sorted { $0.0.localizedStandardCompare($1.0) == .orderedAscending }.map(\.1)
  }
  static func isLocal(_ ip: String) -> Bool {
    let n = ip.split(separator: ".").compactMap { Int($0) }; guard n.count == 4 else { return false }
    return n[0] == 10 || n[0] == 192 && n[1] == 168 || n[0] == 172 && (16...31).contains(n[1]) || n[0] == 100 && (64...127).contains(n[1])
  }
  /// The same number each time, so that phones find the Mac again after a restart.
  func start(ports: [UInt16] = [8642, 8643, 8644]) {
    guard let p = ports.first, let number = NWEndpoint.Port(rawValue: p) else { changed(nil, "Phones can't connect right now. Close other programs, or restart the Mac, and try again."); return }
    let tcp = NWParameters.tcp; tcp.allowLocalEndpointReuse = true; tcp.prohibitedInterfaceTypes = [.cellular]
    guard let l = try? NWListener(using: tcp, on: number) else { return start(ports: Array(ports.dropFirst())) }
    listener = l
    l.stateUpdateHandler = { [weak self, weak l] s in
      guard let self = self, let l = l, l === self.listener else { return }
      switch s {
      case .ready:
        self.port = l.port?.rawValue ?? p; self.tell()
        self.awake = self.awake ?? ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Collecting results from phones")
        self.timer = self.timer ?? Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.tell() }
      case .failed: l.cancel(); self.listener = nil; self.start(ports: Array(ports.dropFirst()))
      default: break
      }
    }
    l.newConnectionHandler = { [weak self] in self?.take($0) }
    l.start(queue: .main)
  }
  func stop() {
    timer?.invalidate(); timer = nil; listener?.cancel(); listener = nil; open.values.forEach { $0.cancel() }; open = [:]; shown = nil
    awake.map(ProcessInfo.processInfo.endActivity); awake = nil
  }
  private func tell() {
    let now = Self.addresses().first.map { "http://\($0):\(port)" } ?? ""
    if now != shown { shown = now; now.isEmpty ? changed(nil, "This Mac is not in a Wi-Fi network. Join the hall's Wi-Fi or a phone's hotspot. The code then appears by itself.") : changed(now, nil) }
  }
  private func take(_ c: NWConnection) {
    guard open.count < 100 else { c.cancel(); return }
    let id = ObjectIdentifier(c); open[id] = c
    c.stateUpdateHandler = { [weak self] s in switch s { case .failed, .cancelled: self?.open[id] = nil; default: break } }
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak c] in c?.cancel() }   // nobody may keep a line busy
    c.start(queue: .main); more(c, Data())
  }
  private func more(_ c: NWConnection, _ so: Data) {
    c.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] d, _, ended, error in
      guard let self = self, error == nil else { c.cancel(); return }
      let all = so + (d ?? Data())
      switch PhoneRequest.read(all) {
      case .more: ended ? c.cancel() : self.more(c, all)
      case .bad: self.send(c, 400, "application/json", Data("{\"error\":\"Bad request.\"}".utf8))
      case .done(let r): self.reply(c, r)
      }
    }
  }
  private func reply(_ c: NWConnection, _ r: PhoneRequest) {
    // Another website can't reach this door through a helper's browser: the name must be this Mac's own address.
    guard (Self.addresses() + ["127.0.0.1"]).contains(where: { r.host == "\($0):\(port)" }) else { return send(c, 403, "text/plain", Data("Scan the code again.".utf8)) }
    if r.path.hasPrefix("/api/") { answer(r) { [weak self] s, body in self?.send(c, s, "application/json", Data(body.utf8)) } }
    else if r.method == "GET", r.path == "/" { send(c, 200, "text/html; charset=utf-8", page) }
    else { send(c, 404, "text/plain", Data("Not found.".utf8)) }
  }
  private func send(_ c: NWConnection, _ status: Int, _ type: String, _ body: Data) {
    let csp = "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
    let head = "HTTP/1.1 \(status) \(status == 200 ? "OK" : "Error")\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\nContent-Security-Policy: \(csp)\r\n\r\n"
    c.send(content: Data(head.utf8) + body, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in c.cancel() })
  }
}
