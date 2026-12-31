import CoreMIDI
import Foundation

/// UMP message sizes in 32-bit words, by message type (high nibble of the first word).
let umpWords = [1, 1, 1, 2, 2, 4, 1, 1, 2, 2, 2, 3, 3, 4, 4, 4]

/// Listens to one MIDI source by display name. Uses the MIDI 1.0 Universal MIDI Packet API (macOS 11+).
final class MIDIInput {
  var onEvent: (Event) -> Void = { _ in }
  var onConnection: (Bool) -> Void = { _ in }
  var deviceName: String
  private var client = MIDIClientRef(), port = MIDIPortRef(), source = MIDIEndpointRef()

  init(deviceName: String) { self.deviceName = deviceName }

  func start() -> Bool {
    let ok1 = MIDIClientCreateWithBlock("DialBridge" as CFString, &client) { [weak self] note in
      if note.pointee.messageID == .msgSetupChanged { DispatchQueue.main.async { self?.attach() } }
    }
    guard ok1 == noErr else { return false }
    let ok2 = MIDIInputPortCreateWithProtocol(client, "DialBridge In" as CFString, ._1_0, &port) { [weak self] list, _ in
      let events = MIDIInput.parse(list)
      guard !events.isEmpty else { return }
      DispatchQueue.main.async { events.forEach { self?.onEvent($0) } }
    }
    guard ok2 == noErr else { return false }
    attach()
    return true
  }

  /// (Re)attaches to the named device. Called at start and whenever MIDI setup changes (plug/unplug).
  func attach() {
    var found = MIDIEndpointRef()
    for i in 0..<MIDIGetNumberOfSources() {
      let s = MIDIGetSource(i)
      var name: Unmanaged<CFString>?
      if MIDIObjectGetStringProperty(s, kMIDIPropertyDisplayName, &name) == noErr,
         (name?.takeRetainedValue() as String?) == deviceName { found = s; break }
    }
    if found == source && found != 0 { return }
    if source != 0 { MIDIPortDisconnectSource(port, source); source = 0 }
    if found != 0, MIDIPortConnectSource(port, found, nil) == noErr { source = found }
    onConnection(source != 0)
  }

  /// Extracts MIDI 1.0 channel-voice messages (UMP message type 0x2) from an event list.
  static func parse(_ list: UnsafePointer<MIDIEventList>) -> [Event] {
    var out: [Event] = []
    var packet = UnsafeRawPointer(list).advanced(by: MemoryLayout<MIDIEventList>.offset(of: \.packet)!)
      .assumingMemoryBound(to: MIDIEventPacket.self)
    for _ in 0..<list.pointee.numPackets {
      // Read in place: packets are variable length, so copying the whole 64-word struct could read past the list.
      let words = UnsafeRawPointer(packet).advanced(by: MemoryLayout<MIDIEventPacket>.offset(of: \.words)!)
      let end = min(Int(packet.pointee.wordCount), 64)
      var i = 0
      while i < end {
        let w = words.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self), type = Int(w >> 28)
        if type == 0x2, let e = decode([UInt8((w >> 16) & 0xFF), UInt8((w >> 8) & 0x7F), UInt8(w & 0x7F)]) { out.append(e) }
        i += umpWords[type]
      }
      packet = UnsafePointer(MIDIEventPacketNext(packet))
    }
    return out
  }
}
