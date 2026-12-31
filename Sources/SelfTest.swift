import Cocoa
import CoreMIDI
import Foundation

/// Offline checks: never talks to Lightroom or MIDI hardware. Run with `DialBridge --selftest`.
enum SelfTest {
  static func run() -> Bool {
    Log.enabled = false
    var failures = 0
    func check(_ ok: Bool, _ name: String) { if !ok { failures += 1; print("FAIL", name) } }

    check(decode([0xB0, 33, 1]) == .turn(33, 1), "CC +1")
    check(decode([0xB0, 33, 127]) == .turn(33, -1), "CC -1")
    check(decode([0xB0, 33, 65]) == .turn(33, -63), "CC -63")
    check(decode([0xB0, 33, 0]) == nil && decode([0xB0, 33, 64]) == nil, "CC 0/64 ignored")
    check(decode([0x90, 66, 64]) == .press(66), "note on")
    check(decode([0x90, 66, 0]) == .release(66) && decode([0x80, 66, 0]) == .release(66), "note off")
    check(decode([0xE0, 0, 0]) == nil && decode([0xB0, 1]) == nil, "other / short ignored")

    let m = Mapping.defaults
    check(m.param(33) == "Exposure2012" && m.param(1) == "HueAdjustmentRed" && m.param(32) == "GrayMixerMagenta", "dial params")
    check(m.action(66, fn: false) == .command("rating1"), "rating button")
    check(m.action(76, fn: true) == .command("ratingIncrease") && m.action(66, fn: true) == .command("rating1"), "fn layer falls back")
    check(m.action(33, fn: false) == .reset, "dial press resets")
    check(m.action(102, fn: false) == .key("\\") && keyCodes["\\"] == 42 && keyCodes["g"] == 5, "key buttons")
    check(m.action(999, fn: false) == .none, "unknown id")

    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("dialbridge-selftest-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: tmp) }
    do {
      let loaded = try Mapping.load(from: tmp)     // writes defaults, reads them back
      check(loaded.dials.count == m.dials.count && loaded.buttons.count == m.buttons.count, "json round trip")
      try Data("{\"buttons\":{\"80\":{\"preset\":\"My look\"}}}".utf8).write(to: tmp)
      let partial = try Mapping.load(from: tmp)
      check(partial.action(80, fn: false) == .preset("My look") && partial.midiDeviceName == "Loupedeck+"
            && partial.action(66, fn: false) == .command("rating1"), "partial json keeps defaults")
      try Data("{\"buttons\":{\"66\":{}},\"dials\":{\"33\":null},\"fnDialMultiplier\":999}".utf8).write(to: tmp)
      let unmap = try Mapping.load(from: tmp)
      check(unmap.action(66, fn: false) == .none && unmap.param(33) == nil && unmap.fnDialMultiplier == 20, "unmap + clamp")
      var edited = Mapping.defaults
      edited.dials["41"] = nil; edited.buttons["80"] = .init(preset: "X")
      try edited.save(to: tmp)
      let back = try Mapping.load(from: tmp)
      check(back.param(41) == nil && back.action(80, fn: false) == .preset("X") && back == edited, "save keeps unmapped dials")
      var fnSame = Mapping.defaults
      fnSame.fnButtons["49"] = nil; fnSame.buttons["66"] = nil
      try fnSame.save(to: tmp)
      let fnBack = try Mapping.load(from: tmp)
      check(fnBack == fnSame && fnBack.action(49, fn: true) == .command("setAutoTone"), "save keeps removed Fn actions")
      try Data("{ not json".utf8).write(to: tmp)
      check((try? Mapping.load(from: tmp)) == nil, "broken json is an error, not a crash")
    } catch { check(false, "json: \(error)") }

    // UMP parsing: one MIDI 1.0 CC word, one 2-word MIDI 2.0 message that must be skipped, one note-on word.
    var list = MIDIEventList()
    let words: [UInt32] = [0x20B0_2101, 0x40B0_2100, 0x0000_0001, 0x2090_4240]
    let ok = withUnsafeMutablePointer(to: &list) { p -> Bool in
      var pkt = MIDIEventListInit(p, ._1_0)
      pkt = MIDIEventListAdd(p, MemoryLayout<MIDIEventList>.size, pkt, 0, words.count, words)
      return MIDIInput.parse(p) == [.turn(33, 1), .press(66)]
    }
    check(ok, "UMP parse")

    let language = appLanguage
    let item = Catalog.commands[0], control = Catalog.controls[0]
    appLanguage = "en"; let en = [item.name, control.name]
    appLanguage = "ko"; let ko = [item.name, control.name]
    check(en == ["Undo", "Exposure dial"] && ko == ["실행 취소", "Exposure 다이얼"], "names follow the language")
    appLanguage = language

    _ = NSApplication.shared
    let app = AppController()
    app.buildMenu(); let count = app.item.menu?.items.count
    app.buildMenu()                                // raises if an item is still in the old menu
    check(app.item.menu?.items.count == count, "menu can be rebuilt")
    NSStatusBar.system.removeStatusItem(app.item)

    ConnectionTest.run(check)

    print(failures == 0 ? "selftest PASS" : "selftest FAILED (\(failures))")
    return failures == 0
  }
}
