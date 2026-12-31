import Foundation

/// What a button (or a dial press) does.
enum Action: Equatable {
  case command(String)          // any LrAppController command, e.g. "rating3", "undo"
  case preset(String)           // Lightroom preset name, applied with applyPreset
  case key(String)              // keyboard shortcut sent to Lightroom, e.g. "\\" or "g"
  case reset                    // dial press: reset that dial's parameter to default
  case none
}

/// Raw MIDI decoded into something the bridge understands.
enum Event: Equatable { case turn(Int, Int), press(Int), release(Int) }

func decode(_ b: [UInt8]) -> Event? {
  guard b.count == 3 else { return nil }
  let kind = b[0] & 0xF0, id = Int(b[1]), v = Int(b[2])
  switch kind {
  case 0xB0:
    if (1...63).contains(v) { return .turn(id, v) }
    if (65...127).contains(v) { return .turn(id, v - 128) }
    return nil
  case 0x90: return v > 0 ? .press(id) : .release(id)
  case 0x80: return .release(id)
  default: return nil
  }
}

/// User-editable mapping, stored as JSON in ~/Library/Application Support/DialBridge/mapping.json.
struct Mapping: Codable, Equatable {
  init() {}
  struct Dial: Codable, Equatable { var param: String; var label: String? }
  struct Button: Codable, Equatable {
    var command: String?; var preset: String?; var key: String?; var label: String?
    var action: Action {
      if let command { return .command(command) }
      if let preset { return .preset(preset) }
      if let key { return .key(key) }
      return .none
    }
  }
  var midiDeviceName = "Loupedeck+"
  var fnControl = 110
  var fnDialMultiplier = 5
  var dialPressResets = true
  var dials: [String: Dial] = [:]
  var buttons: [String: Button] = [:]
  var fnButtons: [String: Button] = [:]

  func param(_ id: Int) -> String? { dials[String(id)]?.param }
  func action(_ id: Int, fn: Bool) -> Action {
    if fn, let b = fnButtons[String(id)] { return b.action }
    if let b = buttons[String(id)] { return b.action }
    if dialPressResets, dials[String(id)] != nil { return .reset }
    return .none
  }
}

extension Mapping {
  private enum Keys: String, CodingKey { case midiDeviceName, fnControl, fnDialMultiplier, dialPressResets, dials, buttons, fnButtons }

  /// Any key missing from the file keeps its default; entries in dials/buttons/fnButtons override the default
  /// for that control ID only. An empty object ("80": {}) makes a button do nothing; null removes the entry, so a
  /// dial is unmapped and a Fn button does the same as without Fn.
  init(from decoder: Decoder) throws {
    self = .defaults
    let c = try decoder.container(keyedBy: Keys.self)
    midiDeviceName = try c.decodeIfPresent(String.self, forKey: .midiDeviceName) ?? midiDeviceName
    fnControl = try c.decodeIfPresent(Int.self, forKey: .fnControl) ?? fnControl
    fnDialMultiplier = max(1, min(20, try c.decodeIfPresent(Int.self, forKey: .fnDialMultiplier) ?? fnDialMultiplier))
    dialPressResets = try c.decodeIfPresent(Bool.self, forKey: .dialPressResets) ?? dialPressResets
    for (k, v) in try c.decodeIfPresent([String: Dial?].self, forKey: .dials) ?? [:] { dials[k] = v }
    for (k, v) in try c.decodeIfPresent([String: Button?].self, forKey: .buttons) ?? [:] { buttons[k] = v }
    for (k, v) in try c.decodeIfPresent([String: Button?].self, forKey: .fnButtons) ?? [:] { fnButtons[k] = v }
  }

  /// Writes every setting. A default entry that was removed is written as null so it stays removed on reload.
  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: Keys.self)
    try c.encode(midiDeviceName, forKey: .midiDeviceName)
    try c.encode(fnControl, forKey: .fnControl)
    try c.encode(fnDialMultiplier, forKey: .fnDialMultiplier)
    try c.encode(dialPressResets, forKey: .dialPressResets)
    func withRemovals<T>(_ now: [String: T], _ defaults: [String: T]) -> [String: T?] {
      var out: [String: T?] = now.mapValues { Optional($0) }
      for k in defaults.keys where now[k] == nil { out[k] = .some(nil) }
      return out
    }
    let base = Mapping.defaults
    try c.encode(withRemovals(dials, base.dials), forKey: .dials)
    try c.encode(withRemovals(buttons, base.buttons), forKey: .buttons)
    try c.encode(withRemovals(fnButtons, base.fnButtons), forKey: .fnButtons)
  }

  /// Defaults for Loupedeck+ (control IDs from the Loupedeck 6 software). Every Lightroom name here was checked
  /// against Lightroom 10's LrAppController command list.
  static var defaults: Mapping {
    var m = Mapping()
    func d(_ id: Int, _ p: String, _ l: String) { m.dials[String(id)] = Dial(param: p, label: l) }
    func c(_ id: Int, _ cmd: String, _ l: String, fn: Bool = false) {
      let b = Button(command: cmd, label: l); if fn { m.fnButtons[String(id)] = b } else { m.buttons[String(id)] = b }
    }
    func k(_ id: Int, _ key: String, _ l: String) { m.buttons[String(id)] = Button(key: key, label: l) }
    for (i, color) in ["Red", "Orange", "Yellow", "Green", "Aqua", "Blue", "Purple", "Magenta"].enumerated() {
      d(1 + i, "HueAdjustment" + color, "Hue " + color)
      d(9 + i, "SaturationAdjustment" + color, "Saturation " + color)
      d(17 + i, "LuminanceAdjustment" + color, "Luminance " + color)
      d(25 + i, "GrayMixer" + color, "B&W " + color)
    }
    d(33, "Exposure2012", "Exposure"); d(34, "Blacks2012", "Blacks"); d(35, "Whites2012", "Whites")
    d(36, "Saturation", "Saturation"); d(37, "Vibrance", "Vibrance"); d(38, "Temperature", "Temperature")
    d(39, "Tint", "Tint"); d(40, "Highlights2012", "Highlights"); d(41, "Texture", "D1 · Texture")
    d(42, "Dehaze", "D2 · Dehaze"); d(44, "Shadows2012", "Shadows"); d(45, "Clarity2012", "Clarity")
    d(46, "Contrast2012", "Contrast"); d(48, "straightenAngle", "Crop · Straighten")

    c(49, "setAutoTone", "C1 · Auto tone"); c(50, "setAutoWhiteBalance", "C2 · Auto white balance")
    c(51, "toggleBlackAndWhite", "C3 · Black & white"); c(52, "showClipping", "C4 · Show clipping")
    c(53, "resetCrop", "C5 · Reset crop"); c(54, "resetAllDevelopAdjustments", "C6 · Reset all")
    for r in 0...5 { c(65 + r, "rating\(r)", "\(r) stars") }
    for (i, col) in ["Red", "Yellow", "Green", "Blue", "Purple"].enumerated() { c(71 + i, "colorLabel" + col, col + " label") }
    c(76, "flagPickToggle", "↑ Pick"); c(77, "flagRejectToggle", "↓ Reject")
    c(78, "previousPhoto", "← Previous photo"); c(79, "nextPhoto", "→ Next photo")
    c(88, "openExport", "Export"); c(92, "copyEditSettings", "Copy settings"); c(93, "pasteEditSettings", "Paste settings")
    c(95, "undo", "Undo"); c(96, "redo", "Redo"); c(97, "toggleZoom", "Screen mode · Zoom")
    c(101, "resetCrop", "Default rotation"); c(114, "rotateLeft", "L1 · Rotate left")
    c(115, "rotateRight", "L2 · Rotate right"); c(116, "zoomToFit", "L3 · Zoom to fit")
    k(100, "g", "List · Grid view"); k(102, "\\", "Before / After")
    // P1–P8 (80–87): put Lightroom preset names here, e.g. "preset": "BW 01 Acros".

    c(76, "ratingIncrease", "Fn+↑ Rating +1", fn: true); c(77, "ratingDecrease", "Fn+↓ Rating −1", fn: true)
    c(78, "goBack", "Fn+← Back", fn: true); c(79, "goForward", "Fn+→ Forward", fn: true)
    c(88, "exportWithPrevious", "Fn+Export · Export with previous", fn: true)
    c(92, "showCopyEditSettings", "Fn+Copy · Choose settings to copy", fn: true)
    c(97, "zoomToOneToOne", "Fn+Screen mode · 1:1", fn: true)
    c(114, "flipHorizontal", "Fn+L1 · Flip horizontal", fn: true); c(115, "flipVertical", "Fn+L2 · Flip vertical", fn: true)
    c(116, "zoomToFill", "Fn+L3 · Zoom to fill", fn: true)
    c(49, "cycleCropOverlay", "Fn+C1 · Crop overlay", fn: true); c(50, "toggleHDR", "Fn+C2 · HDR", fn: true)
    c(51, "revealAdjustedControls", "Fn+C3 · Show adjusted", fn: true)
    return m
  }

  static func load(from url: URL) throws -> Mapping {
    if !FileManager.default.fileExists(atPath: url.path) { try defaults.save(to: url) }
    return try JSONDecoder().decode(Mapping.self, from: Data(contentsOf: url))
  }

  func save(to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try e.encode(self).write(to: url, options: .atomic)
  }
}

/// macOS virtual key codes (ANSI layout) for the keys a mapping may name.
let keyCodes: [String: UInt16] = {
  var k: [String: UInt16] = ["\\": 42, "/": 44, ",": 43, ".": 47, ";": 41, "'": 39, "[": 33, "]": 30, "-": 27, "=": 24,
    "`": 50, "space": 49, "return": 36, "tab": 48, "escape": 53, "delete": 51,
    "left": 123, "right": 124, "down": 125, "up": 126]
  let letters: [(String, UInt16)] = [("a",0),("s",1),("d",2),("f",3),("h",4),("g",5),("z",6),("x",7),("c",8),("v",9),("b",11),("q",12),("w",13),("e",14),("r",15),("y",16),("t",17),("o",31),("u",32),("i",34),("p",35),("l",37),("j",38),("k",40),("n",45),("m",46)]
  let digits: [(String, UInt16)] = [("1",18),("2",19),("3",20),("4",21),("6",22),("5",23),("9",25),("7",26),("8",28),("0",29)]
  for (s, c) in letters + digits { k[s] = c }
  return k
}()
