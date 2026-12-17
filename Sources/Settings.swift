import Cocoa
import SwiftUI

/// State for the settings window. The window (and this model) exist only while it is open.
final class SettingsModel: ObservableObject {
  @Published var mapping: Mapping
  @Published var selected: Int? = 33
  @Published var learn = true
  @Published var presets: [String] = []
  @Published var dirty = false
  @Published var status = ""
  @Published var search = ""
  @Published var wheelPage = 0
  @Published var colorKeys = false
  @Published var activeSlot = Slot.turn
  var learnFlash = 0
  @Published var language = appLanguage { didSet { if language != oldValue { appLanguage = language; onLanguage() } } }
  var onLanguage: () -> Void = {}
  @Published var deviceStatus = ""
  @Published var lightroomStatus = ""
  var onSave: (Mapping) -> Void = { _ in }

  init(mapping: Mapping) { self.mapping = mapping }

  func select(_ id: Int) {
    guard Catalog.control(id) != nil else { return }
    learnFlash = id
    activeSlot = Catalog.control(id)?.isDial == true ? .turn : .press
    if (1...32).contains(id) { wheelPage = (id - 1) / 8 }
    if (66...70).contains(id) { colorKeys = false }
    if (71...75).contains(id) { colorKeys = true }
    selected = id
  }
  func changed() { dirty = true }
  func save() { onSave(mapping); dirty = false; status = L("저장됨", "Saved") }
  func restoreDefaults() { mapping = .defaults; dirty = true }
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
}

private let canvasColor = Color(white: 0.085)
private let panelColor = Color(white: 0.125)
private let barColor = Color(white: 0.145)

/// Layout follows the usual controller-editor pattern: top bar with device and application,
/// the device large in the middle, the action library on the right.
struct SettingsView: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    VStack(spacing: 0) {
      topBar
      Divider()
      HStack(spacing: 0) {
        VStack(spacing: 0) {
          DeviceView(model: model)
            .padding(.horizontal, 36).padding(.top, 28).padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          inspector.padding(.horizontal, 24).padding(.bottom, 20)
        }
        .background(canvasColor)
        Divider()
        LibraryView(model: model).frame(width: 330).background(panelColor)
      }
      Divider()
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
      Text("DialBridge").font(.app(15, .bold))
      Divider().frame(height: 22)
      chip(L("기기", "Device"), "Loupedeck+", model.deviceStatus)
      chip(L("앱", "Application"), "Lightroom CC", model.lightroomStatus)
      Text(L("Lightroom Classic은 지원하지 않음", "Lightroom Classic not supported"))
        .font(.app(11, .semibold)).foregroundStyle(Color.orange)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Capsule().fill(Color.orange.opacity(0.12)))
      Spacer()
      PillPicker(selection: $model.language, options: [("system", L("자동", "Auto")), ("ko", "한국어"), ("en", "English")])
        .help(L("앱 언어", "App language"))
    }
    .padding(.horizontal, 16).frame(height: 50)
  }

  func chip(_ title: String, _ name: String, _ status: String) -> some View {
    let ok = status.hasPrefix("●")
    let detail = status.replacingOccurrences(of: "● ", with: "").replacingOccurrences(of: "○ ", with: "").replacingOccurrences(of: "◌ ", with: "")
    return HStack(spacing: 8) {
      Circle().fill(ok ? Color.green : Color.orange).frame(width: 8, height: 8)
      VStack(alignment: .leading, spacing: 0) {
        Text(title).font(.app(10)).foregroundStyle(.secondary)
        Text(name).font(.app(12.5, .semibold))
      }
    }
    .padding(.horizontal, 10).padding(.vertical, 5)
    .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(0.06)))
    .help(detail)
  }

  // MARK: selected control

  @ViewBuilder var inspector: some View {
    if let c = model.control {
      VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .firstTextBaseline) {
          Text(c.name).font(.app(16, .semibold))
          Text(c.isDial ? L("다이얼 · 돌리기와 누르기", "Dial · turn and press") : L("버튼", "Button"))
            .font(.app(11.5)).foregroundStyle(.secondary)
          Spacer()
          Text(L("오른쪽에서 기능을 클릭하거나 컨트롤 위로 끌어다 놓으세요", "Click an action on the right, or drag it onto a control"))
            .font(.app(11.5)).foregroundStyle(.tertiary)
        }
        HStack(spacing: 10) {
          if c.isDial { slot(.turn, L("돌리기", "Turn"), "arrow.left.and.right", c.id) }
          slot(.press, L("누르기", "Press"), "hand.tap", c.id)
          if !c.isDial { slot(.fnPress, L("Fn 누른 채 누르기", "Fn + Press"), "fn", c.id) }
        }
      }
      .padding(14)
      .background(RoundedRectangle(cornerRadius: 12).fill(panelColor))
      .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.07)))
    } else {
      Text(L("그림에서 컨트롤을 클릭하세요. 기기에서 직접 눌러도 됩니다.", "Click a control in the picture, or press it on the device."))
        .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 96)
        .background(RoundedRectangle(cornerRadius: 12).fill(panelColor))
    }
  }

  func slot(_ slot: Slot, _ title: String, _ icon: String, _ id: Int) -> some View {
    let active = model.activeSlot == slot
    let v = model.value(slot, of: id)
    let isDial = Catalog.control(id)?.isDial == true
    let clearable = slot == .turn ? !v.isEmpty : (v != "same" && v != (isDial ? "reset" : ""))
    return HStack(spacing: 10) {
      Image(systemName: icon).font(.app(13)).foregroundStyle(active ? Color.accentColor : .secondary).frame(width: 18)
      VStack(alignment: .leading, spacing: 2) {
        Text(title).font(.app(10.5)).foregroundStyle(.secondary)
        Text(model.describe(v)).font(.app(13, .medium)).lineLimit(1)
      }
      Spacer(minLength: 4)
      if clearable {
        Button { if slot == .turn { model.clearTurn(id) } else { model.assign(slot == .fnPress ? "same" : (isDial ? "reset" : ""), to: id, slot: slot) } } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
        }.buttonStyle(.plain).help(L("기본으로 되돌리기", "Clear"))
      }
    }
    .padding(.horizontal, 12).padding(.vertical, 9)
    .frame(maxWidth: .infinity)
    .background(RoundedRectangle(cornerRadius: 9).fill(active ? Color.accentColor.opacity(0.16) : Color.white.opacity(0.045)))
    .overlay(RoundedRectangle(cornerRadius: 9).stroke(active ? Color.accentColor : Color.white.opacity(0.06), lineWidth: active ? 1.5 : 1))
    .contentShape(Rectangle())
    .onTapGesture { model.activeSlot = slot }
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
        .help(L("켜 두면 기기에서 누른 컨트롤이 그림에서 선택되고, 그동안 Lightroom에는 보내지 않습니다.",
                "When on, pressing a control on the device selects it here and nothing is sent to Lightroom."))
      HStack(spacing: 10) {
        Text(L("Fn + 다이얼 속도", "Fn + dial speed")).font(.app(12.5)).foregroundStyle(.secondary)
        NumberStepper(value: Binding(get: { model.mapping.fnDialMultiplier }, set: { model.mapping.fnDialMultiplier = $0; model.changed() }),
                      range: 1...20, suffix: "×")
      }
      Spacer()
      Text(model.status).font(.app(11.5)).foregroundStyle(.secondary)
      FlatButton(title: L("기본 배치로", "Restore defaults")) { model.restoreDefaults() }
      FlatButton(title: L("저장", "Save"), primary: true, enabled: model.dirty) { model.save() }
        .keyboardShortcut("s")
    }
    .padding(.horizontal, 16).frame(height: 52)
  }
}

// MARK: - Controls drawn in the app's own style (no stock macOS widgets)

private let fieldColor = Color.white.opacity(0.07)
private let accent = Color(red: 0.36, green: 0.52, blue: 1.0)

struct PillPicker: View {
  @Binding var selection: String
  let options: [(String, String)]
  var body: some View {
    HStack(spacing: 2) {
      ForEach(options, id: \.0) { o in
        let on = selection == o.0
        Text(o.1).font(.app(12, on ? .semibold : .regular))
          .foregroundStyle(on ? Color.white : Color.white.opacity(0.6))
          .padding(.horizontal, 12).frame(height: 26)
          .background(Capsule().fill(on ? accent : Color.clear))
          .contentShape(Capsule())
          .onTapGesture { selection = o.0 }
      }
    }
    .padding(3)
    .background(Capsule().fill(Color.black.opacity(0.3)))
    .overlay(Capsule().stroke(Color.white.opacity(0.08)))
  }
}

struct SwitchToggle: View {
  let title: String
  @Binding var isOn: Bool
  var body: some View {
    HStack(spacing: 9) {
      ZStack(alignment: isOn ? .trailing : .leading) {
        Capsule().fill(isOn ? accent : Color.white.opacity(0.16)).frame(width: 34, height: 20)
        Circle().fill(Color.white).frame(width: 16, height: 16).padding(2).shadow(color: .black.opacity(0.3), radius: 1, y: 1)
      }
      Text(title).font(.app(12.5))
    }
    .contentShape(Rectangle())
    .onTapGesture { withAnimation(.easeOut(duration: 0.12)) { isOn.toggle() } }
  }
}

struct NumberStepper: View {
  @Binding var value: Int
  let range: ClosedRange<Int>
  var suffix = ""
  var body: some View {
    HStack(spacing: 0) {
      step("minus", -1)
      Text("\(value)\(suffix)").font(.app(12.5, .semibold)).monospacedDigit().frame(width: 38)
      step("plus", 1)
    }
    .frame(height: 26)
    .background(Capsule().fill(fieldColor))
    .overlay(Capsule().stroke(Color.white.opacity(0.08)))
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
      Text(title).font(.app(12.5, .semibold))
        .foregroundStyle(enabled ? Color.white : Color.white.opacity(0.35))
        .padding(.horizontal, 16).frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 8).fill(primary && enabled ? accent : fieldColor))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(primary && enabled ? 0 : 0.08)))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain).disabled(!enabled)
  }
}

/// Right-hand action library: search on top, folders in the list, category tabs in a strip on the edge.
/// Click an action to put it on the selected slot, or drag it onto a control.
struct LibraryView: View {
  @ObservedObject var model: SettingsModel
  @ObservedObject var ui = LibraryState()

  final class LibraryState: ObservableObject {
    @Published var q = ""
    @Published var preset = ""
    @Published var tab = Tab.all
    @Published var open: Set<String> = ["light"]
  }

  enum Tab: CaseIterable { case all, sliders, commands, presets, keys }

  struct Entry: Hashable { let value: String; let name: String }
  struct Folder { let id: String; let title: String; let icon: String; let tab: Tab; let entries: [Entry] }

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
    let base = Catalog.params.prefix(24).map { Entry(value: "param:" + $0.id, name: $0.name) }
    let color = Catalog.params.dropFirst(24).map { Entry(value: "param:" + $0.id, name: $0.name) }
    var f = [Folder(id: "basic", title: L("일반", "General"), icon: "circle.dashed", tab: .all, entries: basic),
             Folder(id: "light", title: L("조정 슬라이더", "Adjustment sliders"), icon: "slider.horizontal.3", tab: .sliders, entries: base),
             Folder(id: "hsl", title: L("색상 혼합 · 흑백", "Color mixer · B&W"), icon: "paintpalette", tab: .sliders, entries: color)]
    for (i, g) in Catalog.commandGroups.enumerated() {
      f.append(Folder(id: "cmd\(i)", title: g.0, icon: "folder", tab: .commands, entries: g.1.map { Entry(value: "cmd:" + $0.id, name: $0.name) }))
    }
    f.append(Folder(id: "presets", title: L("내 프리셋", "My presets"), icon: "camera.filters", tab: .presets,
                    entries: model.presets.map { Entry(value: "preset:" + $0, name: $0) }))
    f.append(Folder(id: "keys", title: L("키보드 단축키", "Keyboard shortcuts"), icon: "keyboard", tab: .keys,
                    entries: Catalog.keys.map { Entry(value: "key:" + $0, name: SettingsView.keyName($0)) }))
    let q = ui.q.trimmingCharacters(in: .whitespaces)
    return f.filter { ui.tab == .all || $0.tab == ui.tab || $0.id == "basic" }
      .map { q.isEmpty ? $0 : Folder(id: $0.id, title: $0.title, icon: $0.icon, tab: $0.tab, entries: $0.entries.filter { $0.name.localizedCaseInsensitiveContains(q) }) }
      .filter { !q.isEmpty ? !$0.entries.isEmpty : true }
  }

  var body: some View {
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 0) {
        Text(tabInfo(ui.tab).1).font(.app(13, .semibold)).padding(.horizontal, 14).padding(.top, 12)
        HStack(spacing: 6) {
          Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
          TextField(L("기능 검색", "Search actions"), text: $ui.q).textFieldStyle(.plain)
          if !ui.q.isEmpty { Button { ui.q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.plain) }
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color.black.opacity(0.28)))
        .padding(10)
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 1) {
            ForEach(folders, id: \.id) { folder in folderView(folder) }
          }.padding(.horizontal, 6).padding(.bottom, 12)
        }
      }
      Divider()
      VStack(spacing: 4) {
        ForEach(Tab.allCases, id: \.self) { t in
          let info = tabInfo(t)
          Button { ui.tab = t } label: {
            Image(systemName: info.0).font(.app(15))
              .frame(width: 36, height: 36)
              .background(RoundedRectangle(cornerRadius: 8).fill(ui.tab == t ? Color.accentColor.opacity(0.22) : Color.clear))
              .foregroundStyle(ui.tab == t ? Color.accentColor : .secondary)
          }.buttonStyle(.plain).help(info.1)
        }
        Spacer()
      }.padding(.vertical, 10).frame(width: 48).background(Color.black.opacity(0.15))
    }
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
        Image(systemName: f.icon).font(.app(12)).foregroundStyle(.secondary).frame(width: 16)
        Text(f.title).font(.app(12.5, .semibold))
        Spacer()
        Text("\(f.entries.count)").font(.app(11)).foregroundStyle(.tertiary).monospacedDigit()
      }
      .padding(.horizontal, 8).frame(height: 28).contentShape(Rectangle())
    }.buttonStyle(.plain)
    if isOpen {
      if f.id == "presets" && model.presets.isEmpty {
        VStack(alignment: .leading, spacing: 6) {
          TextField(L("프리셋 이름을 입력하고 Return", "Type a preset name and press Return"), text: $ui.preset)
            .textFieldStyle(.plain).padding(.horizontal, 8).frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.28)))
            .onSubmit { if !ui.preset.isEmpty { model.assign("preset:" + ui.preset); ui.preset = "" } }
          Text(L("Lightroom이 연결되면 프리셋 목록이 여기에 나옵니다.", "Your presets appear here once Lightroom is connected."))
            .font(.app(11.5)).foregroundStyle(.secondary)
        }.padding(.leading, 33).padding(.trailing, 8).padding(.vertical, 4)
      }
      ForEach(f.entries, id: \.self) { e in row(e) }
    }
  }

  func row(_ e: Entry) -> some View {
    let current = model.selected.map { model.value(e.value.hasPrefix("param:") ? .turn : model.activeSlot, of: $0) } == e.value
    let usable = !e.value.hasPrefix("param:") || model.control?.isDial == true
    return HStack {
      Text(e.name).font(.app(12.5)).foregroundStyle(usable ? .primary : .tertiary).lineLimit(1)
      Spacer()
      if current { Image(systemName: "checkmark").font(.app(11, .bold)).foregroundStyle(Color.accentColor) }
    }
    .padding(.leading, 33).padding(.trailing, 10).frame(height: 26)
    .background(RoundedRectangle(cornerRadius: 6).fill(current ? Color.accentColor.opacity(0.15) : Color.clear))
    .contentShape(Rectangle())
    .onTapGesture { if usable { model.assign(e.value) } }
    .onDrag { NSItemProvider(object: e.value as NSString) }
    .help(usable ? "" : L("슬라이더는 다이얼에만 넣을 수 있습니다", "Sliders go on dials only"))
  }
}

/// Owns the window; releases everything when it closes so nothing stays in memory.
final class SettingsWindow: NSObject, NSWindowDelegate {
  private var window: NSWindow?
  private(set) var model: SettingsModel?
  var onClose: () -> Void = {}
  var onLanguage: () -> Void = {}

  var isLearning: Bool { window != nil && model?.learn == true }

  func show(mapping: Mapping, presets: [String], save: @escaping (Mapping) -> Void) {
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
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 780),
                     styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
    w.title = L("DialBridge 설정", "DialBridge Settings")
    w.isReleasedWhenClosed = false
    w.appearance = NSAppearance(named: .darkAqua)
    w.contentViewController = NSHostingController(rootView: SettingsView(model: m))
    w.center()
    w.delegate = self
    model = m; window = w
    NSApp.activate(ignoringOtherApps: true)
    w.makeKeyAndOrderFront(nil)
  }

  func windowShouldClose(_ w: NSWindow) -> Bool {
    guard let m = model, m.dirty else { return true }
    let a = NSAlert()
    a.messageText = L("저장하지 않은 변경이 있어요", "You have unsaved changes")
    a.addButton(withTitle: L("저장", "Save")); a.addButton(withTitle: L("버리기", "Discard")); a.addButton(withTitle: L("취소", "Cancel"))
    switch a.runModal() {
    case .alertFirstButtonReturn: m.save(); return true
    case .alertSecondButtonReturn: return true
    default: return false
    }
  }

  func windowWillClose(_ n: Notification) {
    window?.contentViewController = nil
    window = nil; model = nil
    onClose()
  }
}
