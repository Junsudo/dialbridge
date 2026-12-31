import Cocoa
import ServiceManagement

let appVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "dev"
/// "system", "ko" or "en". Chosen in Settings; "system" follows macOS.
var appLanguage: String = UserDefaults.standard.string(forKey: "language") ?? "system"
private let systemIsKorean = Locale.preferredLanguages.first?.hasPrefix("ko") == true
var isKorean: Bool { appLanguage == "system" ? systemIsKorean : appLanguage == "ko" }
func L(_ ko: String, _ en: String) -> String { isKorean ? ko : en }

let supportDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/DialBridge")
let mappingURL = supportDir.appendingPathComponent("mapping.json")
let brokenMappingURL = supportDir.appendingPathComponent("mapping-broken.json")

enum Log {
  static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DialBridge.log")
  /// Appends one line; the file is truncated once it passes 256 KB so it can never grow unbounded.
  static var enabled = true   // off in --selftest
  static func write(_ s: String) {
    guard enabled else { return }
    let line = Data("\(ISO8601DateFormatter().string(from: Date())) \(s)\n".utf8)
    if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path), (attrs[.size] as? Int ?? 0) > 256_000 {
      try? FileManager.default.removeItem(at: url)
    }
    if let h = try? FileHandle(forWritingTo: url) { defer { try? h.close() }; _ = try? h.seekToEnd(); try? h.write(contentsOf: line) }
    else { try? line.write(to: url) }
  }
}

let lightroomBundleIDs: Set<String> = ["com.adobe.mas.lightroomCC", "com.adobe.lightroomCC"]
func isLightroom(_ a: NSRunningApplication) -> Bool { lightroomBundleIDs.contains(a.bundleIdentifier ?? "") }

final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let deviceLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
  let lightroomLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
  let lastLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
  let pauseItem = NSMenuItem(title: L("일시 정지", "Pause"), action: #selector(togglePause), keyEquivalent: "p")
  let loginItem = NSMenuItem(title: L("로그인 시 실행", "Open at login"), action: #selector(toggleLogin), keyEquivalent: "")

  var mapping = Mapping.defaults
  let lightroom = Lightroom()
  var midi: MIDIInput!
  var paused = false, fn = false, deviceConnected = false
  var askedForAccessibility = false
  var lastConnectionLog = ""
  var loggedUnmapped: Set<String> = []
  let settings = SettingsWindow()

  func applicationDidFinishLaunching(_ n: Notification) {
    loadMapping()
    buildMenu()
    lightroom.onState = { [weak self] s in self?.logConnection(s); self?.refresh() }
    midi = MIDIInput(deviceName: mapping.midiDeviceName)
    midi.onConnection = { [weak self] ok in
      self?.deviceConnected = ok
      if !ok { self?.fn = false }   // unplugged while Fn was held: its release never arrives
      self?.refresh()
    }
    midi.onEvent = { [weak self] e in self?.handle(e) }
    if !midi.start() { setLast(L("MIDI를 시작하지 못했어요", "Couldn't start MIDI")) }
    // Connect only when Lightroom is running; otherwise wait for it to launch (no polling).
    let ws = NSWorkspace.shared
    ws.notificationCenter.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] n in
      if let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, isLightroom(a) {
        self?.lightroom.connectWhenOpen()
      }
    }
    if ws.runningApplications.contains(where: isLightroom) { lightroom.connectWhenOpen() }
    refresh()
    if !UserDefaults.standard.bool(forKey: "welcomed") {
      UserDefaults.standard.set(true, forKey: "welcomed")
      let a = NSAlert()
      a.messageText = L("DialBridge — Loupedeck+ × Lightroom (CC)", "DialBridge — Loupedeck+ × Lightroom (CC)")
      a.informativeText = L("""
        클라우드 Lightroom(예전 Lightroom CC) 전용이에요. Lightroom Classic에서는 동작하지 않아요.

        1. Lightroom › 환경설정 › 인터페이스 › "외부 컨트롤러 활성화"를 켜고 Lightroom을 다시 시작하세요.
        2. Loupedeck 앱과 Logi Options+는 꺼 주세요.
        3. Lightroom에 페어링 창이 뜨면 Pair를 누르세요.

        버튼 배치는 메뉴바 LD › 설정에서 바꿀 수 있어요.
        """, """
        For the cloud-based Lightroom (formerly Lightroom CC) only. Lightroom Classic is not supported.

        1. In Lightroom › Preferences › Interface, turn on "Enable external controllers" and restart Lightroom.
        2. Quit the Loupedeck app and Logi Options+.
        3. When Lightroom asks to pair, click Pair.

        Change what each control does in the menu bar: LD › Settings.
        """)
      a.addButton(withTitle: L("설정 열기", "Open Settings")); a.addButton(withTitle: L("닫기", "Close"))
      NSApp.activate(ignoringOtherApps: true)
      if a.runModal() == .alertFirstButtonReturn { openSettings() }
    }
  }

  // MARK: Input

  func handle(_ e: Event) {
    switch e {
    case .press(mapping.fnControl): fn = true; refresh(); return
    case .release(mapping.fnControl): fn = false; refresh(); return
    case .release: return
    default: break
    }
    if settings.isLearning {
      if case .turn(let id, _) = e { settings.model?.select(id) }
      if case .press(let id) = e { settings.model?.select(id) }
      return
    }
    guard !paused else { return }
    if !lightroom.isReady { lightroom.connectIfNeeded(); return }
    switch e {
    case .turn(let id, let n):
      guard let p = mapping.param(id) else { unmapped("CC \(id)"); return }
      lightroom.step(p, fn ? n * mapping.fnDialMultiplier : n)
    case .press(let id):
      switch mapping.action(id, fn: fn) {
      case .command(let c): lightroom.send(c); setLast(label(id) ?? c)
      case .reset:
        if let p = mapping.param(id) { lightroom.reset(p); setLast(L("기본값으로: ", "Reset: ") + (mapping.dials[String(id)]?.label ?? p)) }
      case .preset(let name):
        lightroom.applyPreset(named: name) { [weak self] in self?.setLast(L("프리셋 없음: ", "Preset not found: ") + name) }
        setLast(L("프리셋: ", "Preset: ") + name)
      case .key(let k): sendKey(k); setLast(label(id) ?? k)
      case .none: unmapped("Note \(id)")
      }
    case .release: break
    }
  }

  func label(_ id: Int) -> String? { (fn ? mapping.fnButtons[String(id)] : nil)?.label ?? mapping.buttons[String(id)]?.label }

  func unmapped(_ what: String) {
    setLast(L("지정 안 됨: ", "Not mapped: ") + what)
    let line = "unmapped \(what)\(fn ? " (Fn)" : "")"
    if loggedUnmapped.insert(line).inserted { Log.write(line) }   // once per launch: a dial sends dozens of ticks a second
  }

  /// Sends a keyboard shortcut straight to Lightroom. Needs Accessibility permission; asks once per launch.
  func sendKey(_ key: String) {
    guard let code = keyCodes[key.lowercased()] else { setLast(L("알 수 없는 키: ", "Unknown key: ") + key); return }
    let prompt = !askedForAccessibility
    askedForAccessibility = true
    guard AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary) else {
      setLast(L("단축키 버튼에는 손쉬운 사용 권한이 필요해요", "Shortcut buttons need Accessibility permission")); return
    }
    guard let lr = NSWorkspace.shared.runningApplications.first(where: isLightroom) else { return }
    let src = CGEventSource(stateID: .hidSystemState)
    for down in [true, false] { CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)?.postToPid(lr.processIdentifier) }
  }

  // MARK: Menu

  func buildMenu() {
    let m = item.menu ?? NSMenu()
    m.removeAllItems()   // rebuilt after a language change; an item can't be added while it is still in a menu
    m.autoenablesItems = false
    m.delegate = self
    for line in [deviceLine, lightroomLine, lastLine] { line.isEnabled = false; m.addItem(line) }
    m.addItem(.separator())
    pauseItem.target = self; m.addItem(pauseItem)
    loginItem.target = self; m.addItem(loginItem)
    m.addItem(.separator())
    m.addItem(menuItem(L("설정…", "Settings…"), #selector(openSettings), ","))
    m.addItem(menuItem(L("매핑 파일 열기…", "Open mapping file…"), #selector(openMapping)))
    m.addItem(menuItem(L("매핑 다시 불러오기", "Reload mapping"), #selector(reloadMapping), "r"))
    m.addItem(menuItem(L("로그 보기", "Show log"), #selector(openLog)))
    m.addItem(menuItem(L("Lightroom 다시 연결", "Reconnect to Lightroom"), #selector(reconnect)))
    m.addItem(.separator())
    let about = NSMenuItem(title: "DialBridge \(appVersion)", action: nil, keyEquivalent: ""); about.isEnabled = false; m.addItem(about)
    m.addItem(withTitle: L("종료", "Quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    item.menu = m
  }

  func menuItem(_ title: String, _ sel: Selector, _ key: String = "") -> NSMenuItem {
    let i = NSMenuItem(title: title, action: sel, keyEquivalent: key); i.target = self; return i
  }

  /// Logs a connection result only when it differs from the last one, so retries don't fill the log.
  func logConnection(_ s: Lightroom.State) {
    let line: String
    switch s {
    case .ready(let v): line = "connected to Lightroom \(v)"
    case .failed(let why): line = why
    default: return
    }
    if line != lastConnectionLog { lastConnectionLog = line; Log.write(line) }
  }

  func setLast(_ s: String) { lastLine.title = s }

  func refresh() {
    deviceLine.title = deviceConnected ? "● \(mapping.midiDeviceName)" : "○ \(mapping.midiDeviceName) " + L("연결 안 됨", "not connected")
    switch lightroom.state {
    case .ready(let v): lightroomLine.title = "● Lightroom \(v)"
    case .connecting: lightroomLine.title = "◌ Lightroom " + L("연결 중…", "connecting…")
    case .idle: lightroomLine.title = "○ Lightroom"
    case .failed(let why): lightroomLine.title = "○ " + why
    }
    if case .ready = lightroom.state, let m = settings.model, m.presets.isEmpty {
      lightroom.presetNames { [weak self] names in self?.settings.model?.presets = names }
    }
    settings.model?.deviceStatus = deviceLine.title
    settings.model?.lightroomStatus = lightroomLine.title
    let ok = deviceConnected && lightroom.isReady
    item.button?.title = paused ? "LD ‖" : (fn ? "LD Fn" : (ok ? "LD ●" : "LD ○"))
    pauseItem.title = paused ? L("다시 켜기", "Resume") : L("일시 정지", "Pause")
  }

  /// Asked only when the menu opens: the login-item status is a call to another process.
  func menuWillOpen(_ menu: NSMenu) { loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off }

  @objc func togglePause() { paused.toggle(); refresh() }

  @objc func toggleLogin() {
    do {
      if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
    } catch { setLast(L("로그인 항목 설정 실패: ", "Login item failed: ") + error.localizedDescription) }
  }

  @objc func openSettings() {
    settings.onLanguage = { [weak self] in
      guard let self else { return }
      self.loginItem.title = L("로그인 시 실행", "Open at login")
      self.buildMenu(); self.refresh()
    }
    if settings.model == nil { reloadMapping() }   // pick up edits made to the file by hand before showing (and saving) it
    settings.show(mapping: mapping, presets: []) { [weak self] m in
      guard let self else { return }
      do { try m.save(to: mappingURL) } catch { self.settings.model?.status = L("저장 실패: ", "Save failed: ") + error.localizedDescription; return }
      self.mapping = m
    }
    if lightroom.isReady { lightroom.presetNames { [weak self] names in self?.settings.model?.presets = names } }
    refresh()
  }

  @objc func openMapping() { NSWorkspace.shared.open(mappingURL) }
  @objc func openLog() { if !FileManager.default.fileExists(atPath: Log.url.path) { Log.write("log created") }; NSWorkspace.shared.open(Log.url) }
  @objc func reconnect() { lightroom.reconnect() }

  @objc func reloadMapping() {
    loadMapping()
    midi.deviceName = mapping.midiDeviceName
    midi.attach()
    lightroom.forgetPresets()
    if let m = settings.model, m.mapping != mapping { m.mapping = mapping }   // an open settings window must not write old values back
    refresh()
  }

  func loadMapping() {
    do { mapping = try Mapping.load(from: mappingURL); setLast(L("매핑 불러옴", "Mapping loaded")) }
    catch {
      mapping = .defaults
      // The next change in Settings writes mapping.json, so keep the user's file.
      try? FileManager.default.removeItem(at: brokenMappingURL)
      try? FileManager.default.copyItem(at: mappingURL, to: brokenMappingURL)
      setLast(L("매핑 파일 오류 · 기본값 사용", "Mapping file error · using defaults"))
      Log.write("mapping.json error (copy kept in mapping-broken.json): \(error)")
    }
  }
}
