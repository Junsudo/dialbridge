import Cocoa
import SwiftUI

/// State for the settings window. The window (and this model) exist only while it is open.
final class SettingsModel: ObservableObject {
  @Published var mapping: Mapping {
    didSet { if oldValue != mapping && !undoing { undoStack.append(oldValue); if undoStack.count > 50 { undoStack.removeFirst() } } }
  }
  @Published var undoStack: [Mapping] = []
  private var undoing = false
  private var savePending = false
  @Published var hover: Int?
  var renderSearch: String?   // render aid only
  @Published var dropTarget: Int?
  @Published var selected: Int? = 33
  @Published var learn = true
  @Published var showFn = false { didSet { if let c = control, !c.isDial { activeSlot = showFn ? .fnPress : .press } } }
  @Published var presets: [String] = []
  @Published var status = ""
  @Published var search = ""
  @Published var wheelPage = 0
  @Published var colorKeys = false
  @Published var activeSlot = Slot.turn
  var learnFlash = 0
  @Published var language = appLanguage { didSet { if language != oldValue {
    appLanguage = language; UserDefaults.standard.set(language, forKey: "language"); onLanguage()
  } } }
  var onLanguage: () -> Void = {}
  @Published var deviceStatus = ""
  @Published var lightroomStatus = ""
  var onSave: (Mapping) -> Void = { _ in }

  init(mapping: Mapping) { self.mapping = mapping }

  func select(_ id: Int) {
    guard Catalog.control(id) != nil else { return }
    learnFlash = id
    activeSlot = Catalog.control(id)?.isDial == true ? .turn : (showFn ? .fnPress : .press)
    if (1...32).contains(id) { wheelPage = (id - 1) / 8 }
    if (66...70).contains(id) { colorKeys = false }
    if (71...75).contains(id) { colorKeys = true }
    selected = id
  }
  /// Every change is written right away (coalesced to once per run-loop turn); there is no Save button.
  func changed() {
    guard !savePending else { return }
    savePending = true
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.savePending = false
      self.status = L("변경 사항 저장됨", "Changes saved")
      self.onSave(self.mapping)
    }
  }
  func undo() {
    guard let last = undoStack.popLast() else { return }
    undoing = true; mapping = last; undoing = false
    changed()
  }
  func restoreDefaults() {
    let a = NSAlert()
    a.messageText = L("모든 컨트롤을 기본 배치로 되돌릴까요?", "Reset every control to the default layout?")
    a.informativeText = L("실행 취소로 다시 되돌릴 수 있습니다.", "You can bring your layout back with Undo.")
    a.addButton(withTitle: L("기본 배치로", "Reset")); a.addButton(withTitle: L("취소", "Cancel"))
    guard a.runModal() == .alertFirstButtonReturn else { return }
    mapping = .defaults; changed()
  }
}

/// One menu value per action: "" nothing, "same" (Fn: same as without Fn), "reset", "cmd:…", "preset:…", "key:…".
enum Choice {
  static func of(_ b: Mapping.Button?, fn: Bool, isDial: Bool, resets: Bool) -> String {
    guard let b else { return fn ? "same" : (isDial && resets ? "reset" : "") }
    if let c = b.command { return "cmd:" + c }
    if let p = b.preset { return "preset:" + p }
    if let k = b.key { return "key:" + k }
    return ""
  }
  static func button(_ v: String) -> Mapping.Button?? {
    if v == "same" || v == "reset" { return .some(nil) }
    if v.hasPrefix("cmd:") { return .init(command: String(v.dropFirst(4))) }
    if v.hasPrefix("preset:") { return .init(preset: String(v.dropFirst(7))) }
    if v.hasPrefix("key:") { return .init(key: String(v.dropFirst(4))) }
    return .some(.init())
  }
}

enum Slot { case turn, press, fnPress }

extension SettingsModel {
  var control: Catalog.Control? { selected.flatMap(Catalog.control) }

  /// What a slot currently does, as a menu value (see Choice).
  func value(_ slot: Slot, of id: Int) -> String {
    let key = String(id), isDial = Catalog.control(id)?.isDial == true
    switch slot {
    case .turn: return mapping.param(id).map { "param:" + $0 } ?? ""
    case .press: return Choice.of(mapping.buttons[key], fn: false, isDial: isDial, resets: mapping.dialPressResets)
    case .fnPress: return Choice.of(mapping.fnButtons[key], fn: true, isDial: false, resets: false)
    }
  }

  func describe(_ v: String) -> String {
    if v.isEmpty { return L("아무것도 안 함", "Nothing") }
    if v == "same" { return L("그냥 누를 때와 같음", "Same as without Fn") }
    if v == "reset" { return L("기본값으로 되돌리기", "Reset to default") }
    if v.hasPrefix("param:") { return Catalog.name(param: String(v.dropFirst(6))) }
    if v.hasPrefix("cmd:") { return Catalog.name(command: String(v.dropFirst(4))) }
    if v.hasPrefix("preset:") { return L("프리셋 · ", "Preset · ") + v.dropFirst(7) }
    if v.hasPrefix("key:") { return L("단축키 · ", "Shortcut · ") + SettingsView.keyName(String(v.dropFirst(4))) }
    return v
  }

  /// Assigns a library value. Slider values go to the dial's turn; everything else to the chosen press slot.
  func assign(_ v: String, to id: Int? = nil, slot: Slot? = nil) {
    guard let id = id ?? selected, let c = Catalog.control(id) else { return }
    let key = String(id)
    if v.hasPrefix("param:") {
      guard c.isDial else { status = L("슬라이더는 다이얼에만 지정할 수 있어요", "Sliders can only go on dials"); return }
      mapping.dials[key] = Mapping.Dial(param: String(v.dropFirst(6)), label: nil)
    } else {
      var target = slot ?? (id == selected ? activeSlot : .press)
      if target == .turn { target = .press }
      if target == .fnPress && c.isDial { target = .press }
      let b: Mapping.Button?
      switch v {
      case "same", "reset": b = nil
      case "": b = .init()
      default: b = Choice.button(v) ?? nil
      }
      if target == .fnPress { mapping.fnButtons[key] = b } else { mapping.buttons[key] = b }
    }
    selected = id
    changed()
  }

  func clearTurn(_ id: Int) { mapping.dials[String(id)] = nil; changed() }

  /// Delete key: puts the active slot of the selected control back to its default.
  func clearActiveSlot() {
    guard let id = selected, let c = Catalog.control(id) else { return }
    switch activeSlot {
    case .turn: if c.isDial { clearTurn(id) }
    case .press: assign(c.isDial ? "reset" : "", to: id, slot: .press)
    case .fnPress: assign("same", to: id, slot: .fnPress)
    }
  }

  /// Tab key: next slot of the selected control.
  func nextSlot() {
    guard let c = control else { return }
    let slots: [Slot] = c.isDial ? [.turn, .press] : [.press, .fnPress]
    activeSlot = slots[((slots.firstIndex(of: activeSlot) ?? -1) + 1) % slots.count]
  }

  /// Arrow keys: selects the nearest control in that direction on the drawing.
  func move(dx: CGFloat, dy: CGFloat) {
    let parts = DeviceLayout.parts(page: wheelPage, colorKeys: colorKeys).filter { $0.id > 0 }
    guard let cur = parts.first(where: { $0.id == selected }) else { if let f = parts.first { select(f.id) }; return }
    var best: (Int, CGFloat)?
    for p in parts where p.id != cur.id {
      let along = (p.x - cur.x) * dx + (p.y - cur.y) * dy
      let across = abs((p.x - cur.x) * dy) + abs((p.y - cur.y) * dx)
      guard along > 1, across < along * 1.5 + 4 else { continue }
      let cost = along + across * 2.5
      if best == nil || cost < best!.1 { best = (p.id, cost) }
    }
    if let b = best { select(b.0) }
  }
}

// Palette follows Lightroom's own dark UI: near-black work area, charcoal panels, crisp black separators.
private let canvasColor = Color(white: 0.075)
private let panelColor = Color(white: 0.15)
private let barColor = Color(white: 0.15)
private let hairline = Color.black.opacity(0.55)

/// Layout follows the usual controller-editor pattern: top bar with device and application,
/// the device large in the middle, the action library on the right.
struct SettingsView: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    VStack(spacing: 0) {
      topBar
      Rectangle().fill(hairline).frame(height: 1)
      HStack(spacing: 0) {
        VStack(spacing: 0) {
          Spacer(minLength: 20)
          DeviceView(model: model).padding(.horizontal, 32)
          Spacer(minLength: 20)
        }
        .background(Color(white: 0.105))
        .overlay(alignment: .bottom) { hoverCaption.padding(.bottom, 22) }
        Rectangle().fill(hairline).frame(width: 1)
        VStack(spacing: 0) {
          inspector.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 14)
          Rectangle().fill(hairline).frame(height: 1)
          LibraryView(model: model)
        }
        .frame(width: 340).background(panelColor)
      }
      Rectangle().fill(hairline).frame(height: 1)
      footer
    }
    .frame(minWidth: 1100, minHeight: 720)
    .font(.app(13))
    .background(barColor)
    .preferredColorScheme(.dark)
  }

  // MARK: top bar

  var topBar: some View {
    HStack(spacing: 14) {
      Text("DialBridge").font(.app(13, .semibold))
      chip(L("기기", "Device"), "Loupedeck+", model.deviceStatus)
      chip(L("앱", "Application"), "Lightroom CC", model.lightroomStatus)
      Spacer()
    }
    .padding(.horizontal, 16).frame(height: 38)
  }

  func chip(_ title: String, _ name: String, _ status: String) -> some View {
    let ok = status.hasPrefix("●")
    let detail = status.replacingOccurrences(of: "● ", with: "").replacingOccurrences(of: "○ ", with: "").replacingOccurrences(of: "◌ ", with: "")
    return HStack(spacing: 7) {
      Circle().fill(ok ? Color.green : Color.orange).frame(width: 6, height: 6)
      Text(title).font(.app(12)).foregroundStyle(.secondary)
      Text(name).font(.app(12, .semibold))
    }
    .padding(.leading, 6)
    .help(name == "Lightroom CC" ? detail + L("\nLightroom Classic은 지원하지 않습니다.", "\nLightroom Classic is not supported.") : detail)
  }

  /// One quiet line under the device saying what the control under the pointer does now.
  @ViewBuilder var hoverCaption: some View {
    if let id = model.hover, id > 0, let c = Catalog.control(id) {
      HStack(spacing: 14) {
        Text(Self.shortName(c)).font(.app(12, .semibold)).foregroundStyle(Color.white.opacity(0.92))
        if c.isDial { captionPair(L("돌리기", "Turn"), model.describe(model.value(.turn, of: id))) }
        captionPair(L("누르기", "Press"), model.describe(model.value(.press, of: id)))
        if !c.isDial {
          let fn = model.value(.fnPress, of: id)
          if fn != "same" { captionPair(L("Fn + 누르기", "Fn + Press"), model.describe(fn)) }
        }
      }
      .lineLimit(1).allowsHitTesting(false)
    }
  }
  func captionPair(_ k: String, _ v: String) -> some View {
    HStack(spacing: 6) {
      Text(k).font(.app(11)).foregroundStyle(Color.white.opacity(0.42))
      Text(v).font(.app(12)).foregroundStyle(Color.white.opacity(0.8))
    }
  }

  // MARK: selected control

  @ViewBuilder var inspector: some View {
    if let c = model.control {
      VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .firstTextBaseline) {
          Text(Self.shortName(c)).font(.app(13, .semibold))
          Spacer()
        }
        VStack(spacing: 6) {
          if c.isDial { slot(.turn, L("돌리기", "Turn"), "arrow.left.and.right", c.id) }
          slot(.press, L("누르기", "Press"), "hand.tap", c.id)
          if !c.isDial { slot(.fnPress, L("Fn 누른 채 누르기", "Fn + Press"), "fn", c.id) }
        }
      }
    } else {
      Text(L("그림에서 컨트롤을 클릭하세요. 기기에서 직접 눌러도 됩니다.", "Click a control in the picture, or press it on the device."))
        .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 96)
    }
  }

  /// Says where the next library click lands.
  func slotHint(_ c: Catalog.Control) -> String {
    let name: String
    switch model.activeSlot {
    case .turn: name = L("돌리기", "Turn")
    case .press: name = L("누르기", "Press")
    case .fnPress: name = L("Fn 누른 채 누르기", "Fn + Press")
    }
    return L("오른쪽에서 기능을 고르면 ‘\(name)’에 들어갑니다. 다른 칸을 누르면 그 칸으로 바뀝니다.",
             "Pick an action on the right to set “\(name)”. Click the other box to switch.")
  }

  func slot(_ slot: Slot, _ title: String, _ icon: String, _ id: Int) -> some View {
    let active = model.activeSlot == slot
    let v = model.value(slot, of: id)
    let isDial = Catalog.control(id)?.isDial == true
    let clearable = slot == .turn ? !v.isEmpty : (v != "same" && v != (isDial ? "reset" : ""))
    return HStack(spacing: 10) {
      VStack(alignment: .leading, spacing: 2) {
        Text(title).font(.app(11, active ? .semibold : .regular)).foregroundStyle(active ? accent : .secondary)
        Text(model.describe(v)).font(.app(12, .medium)).lineLimit(1)
      }
      Spacer(minLength: 4)
      if clearable {
        Button { if slot == .turn { model.clearTurn(id) } else { model.assign(slot == .fnPress ? "same" : (isDial ? "reset" : ""), to: id, slot: slot) } } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
        }.buttonStyle(.plain).help(L("기본으로 되돌리기", "Clear"))
      }
    }
    .padding(.vertical, 8).padding(.leading, 12).padding(.trailing, 10)
    .frame(maxWidth: .infinity)
    .background(Color.white.opacity(active ? 0.09 : 0.03))
    .overlay(alignment: .leading) { Rectangle().fill(active ? accent : Color.clear).frame(width: 2) }
    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    .contentShape(Rectangle())
    .onTapGesture { model.activeSlot = slot }
  }

  /// The control's printed name, without "dial" / "button".
  static func shortName(_ c: Catalog.Control) -> String {
    var n = c.name
    for suffix in [" 다이얼", " dial", " 버튼", " button"] { n = n.replacingOccurrences(of: suffix, with: "") }
    return n
  }

  /// Every dial and button with what it does now; click a row to select that control.
  var overview: some View {
    let items = Catalog.controls.filter { !(1...32).contains($0.id) }
    return ScrollView {
      VStack(alignment: .leading, spacing: 4) {
        overviewGroup(L("다이얼", "Dials"), items.filter { $0.isDial })
        overviewGroup(L("버튼", "Buttons"), items.filter { !$0.isDial }).padding(.top, 10)
      }
    }
    .padding(.top, 12)
    .overlay(alignment: .top) { Rectangle().fill(hairline).frame(height: 1) }
    .frame(maxHeight: .infinity, alignment: .top)
    .padding(.bottom, 10)
  }

  func overviewGroup(_ title: String, _ items: [Catalog.Control]) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title).font(.app(11, .semibold)).foregroundStyle(Color.white.opacity(0.45))
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22, alignment: .leading), count: 4), alignment: .leading, spacing: 0) {
        ForEach(items) { c in
          let on = model.selected == c.id
          HStack(spacing: 6) {
            Text(Self.shortName(c)).font(.app(11)).foregroundStyle(Color.white.opacity(on ? 0.7 : 0.36)).lineLimit(1).frame(width: 70, alignment: .leading)
            Text(model.describe(model.value(c.isDial ? .turn : .press, of: c.id)))
              .font(.app(11, on ? .semibold : .regular)).foregroundStyle(Color.white.opacity(on ? 1 : 0.62)).lineLimit(1)
            Spacer(minLength: 0)
          }
          .frame(height: 19)
          .contentShape(Rectangle())
          .onTapGesture { model.select(c.id) }
        }
      }
    }
  }

  static func keyName(_ k: String) -> String {
    let names: [String: (String, String)] = ["\\": ("\\  전/후 비교", "\\  Before/after"), "g": ("G  그리드", "G  Grid"),
      "space": ("Space", "Space"), "return": ("Return", "Return"), "tab": ("Tab", "Tab"), "escape": ("Esc", "Esc"),
      "delete": ("Delete", "Delete"), "left": ("←", "←"), "right": ("→", "→"), "up": ("↑", "↑"), "down": ("↓", "↓")]
    if let n = names[k] { return L(n.0, n.1) }
    return k.uppercased()
  }

  // MARK: footer

  var footer: some View {
    HStack(spacing: 22) {
      SwitchToggle(title: L("기기에서 눌러 선택", "Select by pressing on device"), isOn: $model.learn)
        .help(L("켜 두면 이 창이 앞에 있는 동안 기기에서 누른 컨트롤이 그림에서 선택되고 Lightroom에는 보내지 않습니다.",
                "When on, and while this window is in front, pressing a control on the device selects it here and nothing is sent to Lightroom."))
      HStack(spacing: 10) {
        Text(L("Fn + 다이얼 속도", "Fn + dial speed")).font(.app(12)).foregroundStyle(.secondary)
        NumberStepper(value: Binding(get: { model.mapping.fnDialMultiplier }, set: { model.mapping.fnDialMultiplier = $0; model.changed() }),
                      range: 1...20, suffix: "×")
      }
      Spacer()
      PillPicker(selection: Binding(get: { isKorean ? "ko" : "en" }, set: { model.language = $0 }),
                 options: [("ko", "한국어"), ("en", "English")])
      Rectangle().fill(hairline).frame(width: 1, height: 16)
      Text(model.status).font(.app(11)).foregroundStyle(.secondary)
      FlatButton(title: L("실행 취소", "Undo"), enabled: !model.undoStack.isEmpty) { model.undo() }
        .keyboardShortcut("z")
      FlatButton(title: L("기본 배치로", "Restore defaults")) { model.restoreDefaults() }
    }
    .padding(.horizontal, 16).frame(height: 52)
  }
}

// MARK: - Controls drawn in the app's own style (no stock macOS widgets)

private let fieldColor = Color.white.opacity(0.07)
private let accent = Color(white: 0.92)

struct PillPicker: View {
  @Binding var selection: String
  let options: [(String, String)]
  var body: some View {
    HStack(spacing: 10) {
      ForEach(options, id: \.0) { o in
        let on = selection == o.0
        Text(o.1).font(.app(11, on ? .semibold : .regular))
          .foregroundStyle(on ? Color.white.opacity(0.9) : Color.white.opacity(0.4))
          .contentShape(Rectangle())
          .onTapGesture { selection = o.0 }
      }
    }
  }
}

struct SwitchToggle: View {
  let title: String
  @Binding var isOn: Bool
  var body: some View {
    HStack(spacing: 9) {
      ZStack(alignment: isOn ? .trailing : .leading) {
        Capsule().fill(isOn ? Color(white: 0.78) : Color(white: 0.26)).frame(width: 30, height: 18)
        Circle().fill(isOn ? Color(white: 0.1) : Color(white: 0.6)).frame(width: 14, height: 14).padding(2)
      }
      Text(title).font(.app(12)).foregroundStyle(Color.white.opacity(0.8))
    }
    .contentShape(Rectangle())
    .onTapGesture { withAnimation(.easeOut(duration: 0.1)) { isOn.toggle() } }
  }
}

struct NumberStepper: View {
  @Binding var value: Int
  let range: ClosedRange<Int>
  var suffix = ""
  var body: some View {
    HStack(spacing: 0) {
      step("minus", -1)
      Text("\(value)\(suffix)").font(.app(12, .semibold)).monospacedDigit().frame(width: 38)
      step("plus", 1)
    }
    .frame(height: 26)
  }
  func step(_ icon: String, _ d: Int) -> some View {
    let ok = range.contains(value + d)
    return Image(systemName: icon).font(.app(10, .bold))
      .foregroundStyle(ok ? Color.white.opacity(0.85) : Color.white.opacity(0.25))
      .frame(width: 28, height: 26).contentShape(Rectangle())
      .onTapGesture { if ok { value += d } }
  }
}

struct FlatButton: View {
  let title: String
  var primary = false
  var enabled = true
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Text(title).font(.app(12, primary ? .semibold : .regular))
        .foregroundStyle(primary ? (enabled ? Color.black.opacity(0.9) : Color.white.opacity(0.35)) : Color.white.opacity(enabled ? 0.7 : 0.3))
        .padding(.horizontal, primary ? 18 : 6).frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 3).fill(primary ? Color(white: enabled ? 0.86 : 0.2) : Color.clear))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain).disabled(!enabled)
  }
}

/// Right-hand action library: search on top, folders in the list, category tabs in a strip on the edge.
/// Click an action to put it on the selected slot, or drag it onto a control.
struct LibraryView: View {
  @ObservedObject var model: SettingsModel
  @StateObject private var ui = LibraryState()   // StateObject: search text and open folders survive parent redraws

  final class LibraryState: ObservableObject {
    @Published var q = ""
    @Published var preset = ""
    @Published var tab = Tab.all
    @Published var open: Set<String> = ["light"]
    @Published var hover: String?
  }

  enum Tab: CaseIterable { case all, sliders, commands, presets, keys }

  struct Entry: Hashable {
    let value: String; let name: String
    var other = ""   // English name, so search finds it in either language
    init(value: String, name: String) { self.value = value; self.name = name }
    init(_ kind: String, _ i: Catalog.Item) { value = kind + i.id; name = i.name; other = i.en }
    func matches(_ q: String) -> Bool { name.localizedCaseInsensitiveContains(q) || other.localizedCaseInsensitiveContains(q) }
  }
  struct Folder { let id: String; let title: String; let icon: String; let tab: Tab; let entries: [Entry] }

  func tabShort(_ t: Tab) -> String {
    switch t {
    case .all: return L("전체", "All")
    case .sliders: return L("슬라이더", "Sliders")
    case .commands: return L("기능", "Actions")
    case .presets: return L("프리셋", "Presets")
    case .keys: return L("단축키", "Keys")
    }
  }

  func tabInfo(_ t: Tab) -> (String, String) {
    switch t {
    case .all: return ("square.grid.2x2", L("전체", "All"))
    case .sliders: return ("slider.horizontal.3", L("슬라이더", "Sliders"))
    case .commands: return ("photo.on.rectangle", L("Lightroom 기능", "Lightroom actions"))
    case .presets: return ("camera.filters", L("프리셋", "Presets"))
    case .keys: return ("keyboard", L("단축키", "Keyboard"))
    }
  }

  var folders: [Folder] {
    let isDial = model.control?.isDial == true
    var basic = [Entry(value: "", name: L("아무것도 안 함", "Nothing"))]
    if isDial { basic.insert(Entry(value: "reset", name: L("기본값으로 되돌리기", "Reset to default")), at: 0) }
    if model.activeSlot == .fnPress { basic.insert(Entry(value: "same", name: L("Fn 없이 누를 때와 같음", "Same as without Fn")), at: 0) }
    let base = Catalog.params.prefix(24).map { Entry("param:", $0) }
    let color = Catalog.params.dropFirst(24).map { Entry("param:", $0) }
    var f = [Folder(id: "basic", title: L("일반", "General"), icon: "circle.dashed", tab: .all, entries: basic),
             Folder(id: "light", title: L("조정 슬라이더", "Adjustment sliders"), icon: "slider.horizontal.3", tab: .sliders, entries: base),
             Folder(id: "hsl", title: L("색상 혼합 · 흑백", "Color mixer · B&W"), icon: "paintpalette", tab: .sliders, entries: color)]
    for (i, g) in Catalog.commandGroups.enumerated() {
      f.append(Folder(id: "cmd\(i)", title: g.0, icon: "folder", tab: .commands, entries: g.1.map { Entry("cmd:", $0) }))
    }
    if !isDial && ui.tab != .sliders { f.removeAll { $0.tab == .sliders } }
    f.append(Folder(id: "presets", title: L("내 프리셋", "My presets"), icon: "camera.filters", tab: .presets,
                    entries: model.presets.map { Entry(value: "preset:" + $0, name: $0) }))
    f.append(Folder(id: "keys", title: L("키보드 단축키", "Keyboard shortcuts"), icon: "keyboard", tab: .keys,
                    entries: Catalog.keys.map { Entry(value: "key:" + $0, name: SettingsView.keyName($0)) }))
    let q = ui.q.trimmingCharacters(in: .whitespaces)
    return f.filter { ui.tab == .all || $0.tab == ui.tab || $0.id == "basic" }
      .map { q.isEmpty ? $0 : Folder(id: $0.id, title: $0.title, icon: $0.icon, tab: $0.tab, entries: $0.entries.filter { $0.matches(q) }) }
      .filter { !q.isEmpty ? !$0.entries.isEmpty : true }
  }

  var body: some View {
    HStack(spacing: 0) {
      VStack(spacing: 4) {
        ForEach(Tab.allCases, id: \.self) { t in
          let info = tabInfo(t)
          Button { ui.tab = t } label: {
            VStack(spacing: 4) {
              Image(systemName: info.0).font(.system(size: 14, weight: .light))
              Text(tabShort(t)).font(.app(9.5))
            }
              .frame(width: 60, height: 46)
              .foregroundStyle(ui.tab == t ? AnyShapeStyle(Color.white) : AnyShapeStyle(Color.white.opacity(0.4)))
              .overlay(alignment: .trailing) { Rectangle().fill(ui.tab == t ? accent : Color.clear).frame(width: 2) }
              .contentShape(Rectangle())
          }.buttonStyle(.plain).help(info.1)
        }
        Spacer()
      }.padding(.vertical, 10).frame(width: 60)
      Rectangle().fill(hairline).frame(width: 1)
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 6) {
          Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
          TextField(L("기능 검색", "Search actions"), text: $ui.q).textFieldStyle(.plain)
          if !ui.q.isEmpty { Button { ui.q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.plain) }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(hairline).frame(height: 1) }
        .padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 6)
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 1) {
            if ui.tab == .sliders && model.control?.isDial != true {
              Text(L("슬라이더는 다이얼에만 지정할 수 있습니다. 그림에서 다이얼을 선택하세요.", "Sliders can only go on dials. Select a dial in the picture."))
                .font(.app(11)).foregroundStyle(.secondary).padding(.horizontal, 8).padding(.vertical, 6)
            }
            let shown = folders
            if shown.isEmpty {
              VStack(alignment: .leading, spacing: 4) {
                Text(L("‘\(ui.q)’에 맞는 기능이 없습니다", "Nothing matches “\(ui.q)”")).font(.app(12, .medium))
                Text(L("Lightroom 메뉴에 나오는 이름으로 찾아보세요. 영어 이름도 됩니다.", "Try the name Lightroom uses in its own menus."))
                  .font(.app(11)).foregroundStyle(.secondary)
              }.padding(.horizontal, 8).padding(.top, 10)
            }
            ForEach(shown, id: \.id) { folder in folderView(folder) }
          }.padding(.horizontal, 6).padding(.bottom, 12)
        }
      }
    }
    .onAppear { if let q = model.renderSearch { ui.q = q } }
  }

  @ViewBuilder func folderView(_ f: Folder) -> some View {
    let searching = !ui.q.trimmingCharacters(in: .whitespaces).isEmpty
    let isOpen = searching || ui.open.contains(f.id) || (f.id == "basic") || (ui.tab != .all && ui.tab != .commands)
    Button {
      if ui.open.contains(f.id) { ui.open.remove(f.id) } else { ui.open.insert(f.id) }
    } label: {
      HStack(spacing: 7) {
        Image(systemName: "chevron.right").font(.app(9, .bold)).rotationEffect(.degrees(isOpen ? 90 : 0))
          .foregroundStyle(.tertiary).frame(width: 10)
        Text(f.title).font(.app(11, .semibold)).foregroundStyle(.secondary)
        Spacer()
        Text("\(f.entries.count)").font(.app(11)).foregroundStyle(.tertiary).monospacedDigit()
      }
      .padding(.horizontal, 8).frame(height: 26).contentShape(Rectangle())
    }.buttonStyle(.plain)
    if isOpen {
      if f.id == "presets" && model.presets.isEmpty {
        VStack(alignment: .leading, spacing: 6) {
          TextField(L("프리셋 이름을 입력하고 Return", "Type a preset name and press Return"), text: $ui.preset)
            .textFieldStyle(.plain).frame(height: 26)
            .overlay(alignment: .bottom) { Rectangle().fill(hairline).frame(height: 1) }
            .onSubmit { if !ui.preset.isEmpty { model.assign("preset:" + ui.preset); ui.preset = "" } }
          Text(L("Lightroom이 연결되면 프리셋 목록이 여기에 나옵니다.", "Your presets appear here once Lightroom is connected."))
            .font(.app(11)).foregroundStyle(.secondary)
        }.padding(.leading, 25).padding(.trailing, 8).padding(.vertical, 4)
      }
      ForEach(f.entries, id: \.self) { e in row(e) }
    }
  }

  func row(_ e: Entry) -> some View {
    let current = model.selected.map { model.value(e.value.hasPrefix("param:") ? .turn : model.activeSlot, of: $0) } == e.value
    let usable = !e.value.hasPrefix("param:") || model.control?.isDial == true
    return HStack {
      Text(e.name).font(.app(11, current ? .semibold : .regular)).foregroundStyle(current ? AnyShapeStyle(accent) : usable ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)).lineLimit(1)
      Spacer()
      if current { Image(systemName: "checkmark").font(.app(11, .bold)).foregroundStyle(accent) }
    }
    .padding(.leading, 25).padding(.trailing, 10).frame(height: 26)
    .background(Color.white.opacity(ui.hover == e.value && usable ? 0.06 : 0))
    .contentShape(Rectangle())
    .onHover { inside in if inside { ui.hover = e.value } else if ui.hover == e.value { ui.hover = nil } }
    .onTapGesture { if usable { model.assign(e.value) } }
    .onDrag { NSItemProvider(object: e.value as NSString) }
    .help(usable ? "" : L("슬라이더는 다이얼에만 넣을 수 있습니다", "Sliders go on dials only"))
  }
}

/// Owns the window; releases everything when it closes so nothing stays in memory.
final class SettingsWindow: NSObject, NSWindowDelegate {
  private var window: NSWindow?
  private(set) var model: SettingsModel?
  private var keyMonitor: Any?
  var onClose: () -> Void = {}
  var onLanguage: () -> Void = {}

  /// Only while the window is in front: with Lightroom in front the device keeps working even if Settings is open.
  var isLearning: Bool { NSApp.isActive && window?.isKeyWindow == true && model?.learn == true }

  func show(mapping: Mapping, presets: [String], inBackground: Bool = false, save: @escaping (Mapping) -> Void) {
    if let window { NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil); return }
    let m = SettingsModel(mapping: mapping)
    m.presets = presets
    m.onSave = save
    m.onLanguage = { [weak self] in
      guard let self, let w = self.window, let m = self.model else { return }
      w.title = L("DialBridge 설정", "DialBridge Settings")
      w.contentViewController = NSHostingController(rootView: SettingsView(model: m))   // rebuild text in the new language
      self.onLanguage()
    }
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 780),
                     styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
    w.title = L("DialBridge 설정", "DialBridge Settings")
    w.isReleasedWhenClosed = false
    w.appearance = NSAppearance(named: .darkAqua)
    w.contentViewController = NSHostingController(rootView: SettingsView(model: m))
    w.center()
    w.delegate = self
    model = m; window = w
    // Arrow keys walk the drawing, Tab switches slot, Delete clears it. Typing in a text field is left alone.
    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      guard let self, let w = self.window, e.window === w, let m = self.model,
            !(w.firstResponder is NSText), e.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return e }
      switch e.keyCode {
      case 123: m.move(dx: -1, dy: 0)
      case 124: m.move(dx: 1, dy: 0)
      case 125: m.move(dx: 0, dy: 1)
      case 126: m.move(dx: 0, dy: -1)
      case 48: m.nextSlot()
      case 51, 117: m.clearActiveSlot()
      default: return e
      }
      return nil
    }
    if inBackground { w.orderBack(nil); return }
    NSApp.activate(ignoringOtherApps: true)
    w.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ n: Notification) {
    if let k = keyMonitor { NSEvent.removeMonitor(k); keyMonitor = nil }
    window?.contentViewController = nil
    window = nil; model = nil
    onClose()
  }
}
