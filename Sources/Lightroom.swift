import Foundation

/// Talks to Lightroom's built-in external-controller WebSocket (Preferences › "Enable external controllers").
/// Everything runs on the main queue. No timers, no polling: it connects when input arrives and stays idle otherwise.
final class Lightroom: NSObject, URLSessionWebSocketDelegate {
  enum State: Equatable { case idle, connecting, ready(String), failed(String) }

  private(set) var state = State.idle { didSet { if state != oldValue { onState(state) } } }
  var onState: (State) -> Void = { _ in }

  private let url: URL
  private let store: UserDefaults
  private var task: URLSessionWebSocketTask?
  private var waiting: [String: ([Any]?) -> Void] = [:]   // called with nil when Lightroom rejects the request
  private var lastAttempt = Date.distantPast
  private var rejected = false                      // pairing refused: wait for reconnect() instead of asking on every dial tick
  private var presetIDs: [String: String]?          // name -> id, fetched only when a preset button is first used
  private var presetLookupInFlight = false
  private lazy var session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: .main)

  private var guid: String? {
    get { store.string(forKey: "lightroomClientGuid") }
    set { store.set(newValue, forKey: "lightroomClientGuid") }
  }

  init(url: URL = URL(string: "ws://127.0.0.1:7682")!, store: UserDefaults = .standard) {
    self.url = url; self.store = store
  }

  /// Drops whatever connection there is and starts over. For the menu item and a freshly launched Lightroom.
  func reconnect() {
    close(.idle)
    rejected = false; lastAttempt = .distantPast
    connectIfNeeded()
  }

  var isReady: Bool { if case .ready = state { return true }; return false }

  /// Connects if needed. Attempts are at most one per second so a closed Lightroom can't cause a retry storm.
  func connectIfNeeded() {
    guard task == nil, !rejected, Date().timeIntervalSince(lastAttempt) > 1 else { return }
    lastAttempt = Date()
    state = .connecting
    let t = session.webSocketTask(with: url)
    t.maximumMessageSize = 4 << 20
    task = t
    t.resume()
    receive(on: t)
    let params: [Any] = ["DialBridge", appVersion, (guid as Any?) ?? NSNull()]
    send("register", params, force: true) { [weak self] r in
      guard let self else { return }
      if let r, let g = r.first as? String {
        self.guid = g
        self.state = .ready(r.count > 1 ? "\(r[1])" : "")
      } else {
        // Refused, or the saved pairing is no longer valid: pair from scratch next time.
        self.guid = nil; self.rejected = true
        self.close(.failed(L("Lightroom 페어링 안 됨 · ‘Lightroom 다시 연결’을 누르고 Pair를 선택",
                             "Not paired · choose “Reconnect to Lightroom”, then click Pair")))
      }
    }
  }

  /// Lightroom opens its socket some seconds after launching, and how long varies: try a few times, then stop.
  /// After that the next dial movement connects.
  func connectWhenOpen(after delays: [Double] = [0, 3, 3, 5, 10, 20, 20]) {
    rejected = false
    tryConnecting(delays)
  }

  private func tryConnecting(_ delays: [Double]) {
    guard let delay = delays.first else { return }
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
      guard let self, !self.isReady, !self.rejected else { return }
      self.connectIfNeeded()
      self.tryConnecting(Array(delays.dropFirst()))
    }
  }

  private func receive(on t: URLSessionWebSocketTask) {
    t.receive { [weak self, weak t] result in
      guard let self, let t, t === self.task else { return }
      switch result {
      case .failure:
        self.close(.failed(L("Lightroom 연결 안 됨 · 실행 중인지, 외부 컨트롤러 설정이 켜져 있는지 확인",
                             "Can't reach Lightroom · is it running with external controllers enabled?")))
      case .success(let message):
        if case .string(let s) = message,
           let o = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any],
           let id = o["requestId"] as? String, let callback = self.waiting.removeValue(forKey: id) {
          if o["success"] as? Bool == true { callback(o["response"] as? [Any] ?? []) }
          else { Log.write("Lightroom rejected request: \(s.prefix(300))"); callback(nil) }
        }
        self.receive(on: t)
      }
    }
  }

  private func close(_ newState: State) {
    task?.cancel(with: .goingAway, reason: nil)
    task = nil
    waiting.removeAll()
    presetLookupInFlight = false; presetWaiters.removeAll()
    state = newState
  }

  /// Sends a request. While not connected the request is dropped (and a connection started), so stale dial
  /// movements are never replayed later.
  func send(_ message: String, _ params: [Any] = [], force: Bool = false, _ callback: (([Any]?) -> Void)? = nil) {
    guard let task, force || isReady else { connectIfNeeded(); return }
    let id = UUID().uuidString
    if let callback {
      guard waiting.count < 1024 else { callback(nil); return }   // Lightroom stopped answering: don't grow forever
      waiting[id] = callback
    }
    let body: [String: Any] = ["requestId": id, "object": NSNull(), "message": message, "params": params]
    guard let data = try? JSONSerialization.data(withJSONObject: body), let text = String(data: data, encoding: .utf8) else { return }
    task.send(.string(text)) { [weak self, weak task] error in
      guard error != nil else { return }
      DispatchQueue.main.async { if let self, task === self.task { self.close(.failed(L("Lightroom 연결 끊김", "Lost connection to Lightroom"))) } }
    }
  }

  func step(_ param: String, _ count: Int) {
    let n = max(-20, min(20, count))                    // cap a single burst
    for _ in 0..<abs(n) { send(n > 0 ? "increment" : "decrement", [param]) }
  }

  func reset(_ param: String) {
    send("getDefault", [param]) { [weak self] r in if let v = r?.first { self?.send("setValue", [param, v]) } }
  }

  /// Applies a preset by name. The name→ID table is built once, on first use.
  func applyPreset(named name: String, onMissing: @escaping () -> Void) {
    loadPresets { [weak self] table in
      if let id = table[name] { self?.send("applyPreset", [id]) } else { onMissing() }
    }
  }

  /// Preset names in Lightroom's order (for the settings window).
  func presetNames(_ done: @escaping ([String]) -> Void) {
    loadPresets { [weak self] _ in done(self?.presetOrder ?? []) }
  }

  private var presetOrder: [String] = []
  private var presetWaiters: [([String: String]) -> Void] = []

  private func loadPresets(_ done: @escaping ([String: String]) -> Void) {
    if let presetIDs { done(presetIDs); return }
    guard isReady else { connectIfNeeded(); return }
    presetWaiters.append(done)
    guard !presetLookupInFlight else { return }
    presetLookupInFlight = true
    let finish: ([String], [String: String]) -> Void = { [weak self] order, table in
      guard let self else { return }
      self.presetOrder = order; self.presetIDs = table; self.presetLookupInFlight = false
      let w = self.presetWaiters; self.presetWaiters = []
      w.forEach { $0(table) }
    }
    send("getPresetIDs") { [weak self] r in
      guard let self else { return }
      let ids = r?.first as? [String] ?? []
      self.presetNames(of: ids) { names in
        var table: [String: String] = [:], order: [String] = []
        for (id, name) in zip(ids, names) { if let name, table[name] == nil { table[name] = id; order.append(name) } }
        finish(order, table)
      }
    }
  }

  /// Looks names up a few at a time so a large preset library doesn't flood Lightroom. A name it won't give is nil.
  private func presetNames(of ids: [String], _ found: [String?] = [], done: @escaping ([String?]) -> Void) {
    let batch = Array(ids[found.count..<min(found.count + 50, ids.count)])
    if batch.isEmpty { done(found); return }
    var names = [String?](repeating: nil, count: batch.count), remaining = batch.count
    for (i, id) in batch.enumerated() {
      send("getPresetName", [id]) { [weak self] r in
        names[i] = r?.first as? String
        remaining -= 1
        if remaining == 0 { self?.presetNames(of: ids, found + names, done: done) }
      }
    }
  }

  func forgetPresets() { if !presetLookupInFlight { presetIDs = nil } }

  func urlSession(_ s: URLSession, webSocketTask t: URLSessionWebSocketTask, didCloseWith c: URLSessionWebSocketTask.CloseCode, reason: Data?) {
    if t === task { close(.failed(L("Lightroom이 연결을 닫음", "Lightroom closed the connection"))) }
  }
}
