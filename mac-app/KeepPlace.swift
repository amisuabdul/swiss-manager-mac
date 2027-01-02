import AppKit

/// Coming back to the desktop with Swiss-Manager, macOS puts another app in front of it
/// (Finder, WhatsApp), because the window belongs to Wine. This puts Swiss-Manager back,
/// but only if it was the last app used on that desktop.
struct Place {
  private(set) var swissLast = false   // the last app the user chose on that desktop
  private var before = false           // the same, before the app in front now came to the front
  private var changed = -99.0, activated = -99.0, frontIsSwiss = false
  /// macOS picks an app at the same moment as the desktop changes; a person clicks clearly before or after it.
  static let same = 0.35, stay = 1.5

  mutating func activate(swiss: Bool, at t: Double) {
    activated = t; frontIsSwiss = swiss; before = swissLast
    if swiss { swissLast = true }
  }
  mutating func desktopChanged(at t: Double) { changed = t }
  /// Shortly after the desktop changed: should Swiss-Manager come to the front?
  mutating func shouldReturn(swissVisible: Bool) -> Bool {
    guard swissVisible else {
      if !frontIsSwiss, activated < changed - Place.same { swissLast = before }   // that app is on another desktop, so it wasn't chosen on this one
      return false
    }
    if frontIsSwiss { return false }
    if abs(activated - changed) > Place.same { swissLast = false; return false }   // for example a click on WhatsApp in the Dock
    return swissLast
  }
  /// `stay` seconds after another app came to the front at `t`: did the user choose it on this desktop?
  mutating func settled(activatedAt t: Double, swissVisible: Bool) {
    if activated == t, !frontIsSwiss, swissVisible, changed < t - Place.same { swissLast = false }
  }
}

final class KeepPlace: NSObject {
  var place = Place(), log: (String) -> Void = { _ in }
  let bundle: String
  private var latest = 0.0
  init(bundle: String) { self.bundle = bundle }
  var swiss: NSRunningApplication? {
    NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == bundle && $0.processIdentifier != getpid() && $0.activationPolicy == .regular }
  }
  typealias Window = (pid: Int32, frame: CGRect)
  /// Is Swiss-Manager on the desktop the user sees now? While desktops slide, macOS also lists the
  /// windows of the one that is leaving, moved to the side; and an app in full screen covers everything.
  static func sees(swiss: Int32, front: Int32, windows: [Window], screens: [CGRect]) -> Bool {
    let here = windows.filter { w in screens.contains { $0.contains(CGPoint(x: w.frame.midX, y: w.frame.midY)) } }
    guard here.contains(where: { $0.pid == swiss && $0.frame.width > 200 && $0.frame.height > 100 }) else { return false }
    return front == swiss || !here.contains { w in
      w.pid == front && screens.contains { w.frame.width >= $0.width && w.frame.maxY >= $0.maxY && w.frame.height >= $0.height - 50 }
    }
  }
  /// Needs no permission.
  var visible: Bool {
    guard let pid = swiss?.processIdentifier, let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return false }
    let windows: [Window] = all.compactMap { w in
      guard w[kCGWindowLayer as String] as? Int == 0, let p = w[kCGWindowOwnerPID as String] as? Int32,
            let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b) else { return nil }
      return (p, r)
    }
    var ids = [CGDirectDisplayID](repeating: 0, count: 16), n: UInt32 = 0
    CGGetActiveDisplayList(16, &ids, &n)
    return KeepPlace.sees(swiss: pid, front: NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0, windows: windows, screens: ids.prefix(Int(n)).map(CGDisplayBounds))
  }
  var now: Double { ProcessInfo.processInfo.systemUptime }

  func begin() {
    let c = NSWorkspace.shared.notificationCenter
    c.addObserver(self, selector: #selector(activated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
    c.addObserver(self, selector: #selector(changed), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    if NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundle { place.activate(swiss: true, at: now) }
  }
  @objc func activated(_ n: Notification) {
    let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, t = now
    place.activate(swiss: app?.bundleIdentifier == bundle, at: t)
    log("front: \(app?.bundleIdentifier ?? "?")")
    DispatchQueue.main.asyncAfter(deadline: .now() + Place.stay) { [self] in place.settled(activatedAt: t, swissVisible: visible) }
  }
  @objc func changed(_ n: Notification) {
    place.desktopChanged(at: now)
    log("desktop changed")
    let first = now
    latest = first
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [self] in
      guard latest == first else { return }   // already on the way to another desktop
      let seen = visible, back = place.shouldReturn(swissVisible: seen)
      log("Swiss-Manager here: \(seen), bring forward: \(back)")
      if back { bringForward() }
    }
  }
  func bringForward() {
    let asked = swiss?.activate(options: [.activateIgnoringOtherApps]) ?? false
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [self] in
      log("asked: \(asked), now in front: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?")")
    }
  }
}
