import Foundation
import Network

/// Part of --selftest: runs the Lightroom client against a stand-in server on a random loopback port,
/// so pairing, rejection and preset lookup are tested without ever contacting Lightroom.
enum ConnectionTest {
  private final class FakeLightroom {
    let listener: NWListener
    var clients: [NWConnection] = []
    var received: [(message: String, params: [Any])] = []
    /// Returns the response, or nil to reject the request.
    var answer: (String, [Any]) -> [Any]? = { _, _ in [] }

    init(port: NWEndpoint.Port = .any) throws {
      let p = NWParameters.tcp
      p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: port)
      p.allowLocalEndpointReuse = true
      p.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
      listener = try NWListener(using: p)
      listener.newConnectionHandler = { [weak self] c in
        self?.clients.append(c); c.start(queue: .main); self?.read(c)
      }
      listener.start(queue: .main)
    }

    func read(_ c: NWConnection) {
      c.receiveMessage { [weak self] data, _, _, error in
        guard let self, error == nil, let data, !data.isEmpty,
              let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = o["requestId"] as? String, let message = o["message"] as? String else { return }
        let params = o["params"] as? [Any] ?? []
        self.received.append((message, params))
        let r = self.answer(message, params)
        let reply: [String: Any] = ["requestId": id, "success": r != nil, "response": r ?? []]
        c.send(content: try? JSONSerialization.data(withJSONObject: reply),
               contentContext: .init(identifier: "reply", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)]),
               completion: .idempotent)
        self.read(c)
      }
    }

    func count(_ message: String) -> Int { received.filter { $0.message == message }.count }
    func stop() { clients.forEach { $0.cancel() }; listener.cancel() }
  }

  private static func wait(_ seconds: Double = 5, until done: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while !done() && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    return done()
  }

  static func run(_ check: (Bool, String) -> Void) {
    let suite = "dialbridge-selftest-\(UUID().uuidString)"
    guard let store = UserDefaults(suiteName: suite), let server = try? FakeLightroom() else { check(false, "test server"); return }
    defer { server.stop(); store.removePersistentDomain(forName: suite) }
    guard wait(until: { (server.listener.port?.rawValue ?? 0) != 0 }), let port = server.listener.port else { check(false, "test server port"); return }
    let lr = Lightroom(url: URL(string: "ws://127.0.0.1:\(port.rawValue)")!, store: store)

    // Refused pairing: says so, doesn't ask again by itself, and works after "Reconnect".
    server.answer = { _, _ in nil }
    store.set("stale", forKey: "lightroomClientGuid")
    lr.connectIfNeeded()
    check(wait { if case .failed = lr.state { return true }; return false }, "refused pairing is reported")
    check(store.string(forKey: "lightroomClientGuid") == nil, "refused pairing is forgotten")
    _ = wait(1.2) { false }
    lr.connectIfNeeded()
    check(!wait(0.3) { server.count("register") > 1 }, "refused pairing isn't retried by itself")

    server.answer = { message, params in
      switch message {
      case "register": return ["guid-1", "10.0"]
      case "getPresetIDs": return [(0..<120).map { "id\($0)" }]
      case "getPresetName": return params.first as? String == "id7" ? nil : ["Look \(params.first ?? "")"]
      case "getDefault": return [0]
      default: return []
      }
    }
    lr.reconnect()
    check(wait { lr.isReady } && store.string(forKey: "lightroomClientGuid") == "guid-1", "reconnect pairs again")

    // One name Lightroom refuses to give must not block the others.
    var names: [String]?
    lr.presetNames { names = $0 }
    check(wait { names != nil }, "preset lookup finishes")
    check(names?.count == 119 && names?.first == "Look id0" && names?.last == "Look id119", "preset names in order")
    lr.applyPreset(named: "Look id119") {}
    check(wait { server.received.contains { $0.message == "applyPreset" && $0.params.first as? String == "id119" } }, "preset applied by id")

    lr.step("Exposure2012", 3); lr.step("Exposure2012", -100)
    check(wait { server.count("decrement") == 20 } && server.count("increment") == 3, "dial steps, burst capped")
    lr.reset("Tint")
    check(wait { server.count("setValue") == 1 }, "dial press resets")

    // Lightroom quits: noticed, and nothing is replayed.
    server.clients.forEach { $0.cancel() }
    check(wait { !lr.isReady }, "lost connection is noticed")

    // Lightroom launches but opens its socket late: connects by itself.
    server.stop()
    _ = wait(0.2) { false }
    let late = Lightroom(url: URL(string: "ws://127.0.0.1:\(port.rawValue)")!, store: store)
    late.connectWhenOpen(after: [0, 1.1, 1.1, 1.1])
    check(wait(1) { if case .failed = late.state { return true }; return false }, "closed socket is reported")
    guard let second = try? FakeLightroom(port: port) else { check(false, "second test server"); return }
    second.answer = server.answer
    check(wait { late.isReady }, "connects once Lightroom opens its socket")
    second.stop()
  }
}
