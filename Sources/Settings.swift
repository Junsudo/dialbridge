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
  @Published var deviceStatus = ""
  @Published var lightroomStatus = ""
  var onSave: (Mapping) -> Void = { _ in }

  init(mapping: Mapping) { self.mapping = mapping }

  func select(_ id: Int) {
    guard Catalog.control(id) != nil else { return }
    if (1...32).contains(id) { wheelPage = (id - 1) / 8 }
    if (66...70).contains(id) { colorKeys = false }
    if (71...75).contains(id) { colorKeys = true }
    selected = id
  }
  func changed() { dirty = true }
  func save() { onSave(mapping); dirty = false; status = L("저장했어요", "Saved") }
  func restoreDefaults() { mapping = .defaults; dirty = true }
}

enum Kind: String, CaseIterable, Identifiable {
  case command, preset, key, reset, none
  var id: String { rawValue }
  var title: String {
    switch self {
    case .command: return L("Lightroom 기능", "Lightroom action")
    case .preset: return L("프리셋 적용", "Apply preset")
    case .key: return L("단축키", "Keyboard shortcut")
    case .reset: return L("슬라이더 기본값으로", "Reset slider")
    case .none: return L("없음", "Nothing")
    }
  }
}

struct SettingsView: View {
  @ObservedObject var model: SettingsModel


  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 14) {
        Text(L("Lightroom CC 전용 · Lightroom Classic 미지원", "For Lightroom CC (cloud) · Lightroom Classic is not supported"))
          .font(.callout).bold()
        Spacer()
        Text(model.deviceStatus).font(.callout).foregroundStyle(.secondary)
        Text(model.lightroomStatus).font(.callout).foregroundStyle(.secondary)
      }.padding(.horizontal, 12).padding(.vertical, 8)
      Divider()
      DeviceView(model: model).padding(.horizontal, 16).padding(.top, 10).frame(minHeight: 250, idealHeight: 300)
      Divider()
      detail.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      Divider()
      HStack {
        Toggle(L("기기에서 누른 버튼을 화면에서 선택 (켜져 있는 동안 Lightroom엔 안 보냄)",
                 "Pressing a control on the device selects it here (not sent to Lightroom while on)"), isOn: $model.learn)
        Spacer()
        Text(model.status).foregroundStyle(.secondary)
        Button(L("기본값으로", "Restore defaults")) { model.restoreDefaults() }
        Button(L("저장", "Save")) { model.save() }.keyboardShortcut("s").disabled(!model.dirty)
      }.padding(10)
    }
    .frame(minWidth: 820, minHeight: 700)
  }

  var filtered: [Catalog.Control] {
    model.search.isEmpty ? Catalog.controls : Catalog.controls.filter { $0.name.localizedCaseInsensitiveContains(model.search) }
  }

  var controlList: some View {
    VStack(spacing: 0) {
      TextField(L("검색", "Search"), text: $model.search).textFieldStyle(.roundedBorder).padding(8)
      List(selection: $model.selected) {
        ForEach(Array(Set(filtered.map(\.group))).sorted { groupOrder($0) < groupOrder($1) }, id: \.self) { group in
          Section(group) {
            ForEach(filtered.filter { $0.group == group }) { c in
              VStack(alignment: .leading, spacing: 1) {
                Text(c.name)
                if summary(c) != c.name { Text(summary(c)).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
              }.tag(c.id)
            }
          }
        }
      }
    }
  }

  func groupOrder(_ g: String) -> Int { Catalog.controls.firstIndex { $0.group == g } ?? 0 }

  func summary(_ c: Catalog.Control) -> String {
    var parts: [String] = []
    if c.isDial { parts.append(model.mapping.param(c.id).map(Catalog.name(param:)) ?? L("없음", "Nothing")) }
    if !c.isDial || model.mapping.buttons[String(c.id)] != nil || !model.mapping.dialPressResets {
      parts.append((c.isDial ? L("누르면 ", "press: ") : "") + describe(model.mapping.action(c.id, fn: false)))
    }
    return parts.joined(separator: " · ")
  }

  func describe(_ a: Action) -> String {
    switch a {
    case .command(let c): return Catalog.name(command: c)
    case .preset(let p): return L("프리셋: ", "Preset: ") + p
    case .key(let k): return L("키 ", "Key ") + k
    case .reset: return L("기본값으로", "Reset")
    case .none: return L("없음", "Nothing")
    }
  }

  @ViewBuilder var detail: some View {
    if let id = model.selected, let c = Catalog.control(id) {
      Form {
        Section { Text(c.name).font(.title2).bold() }
        if c.isDial {
          Section(L("돌릴 때", "Turn")) {
            Picker(L("슬라이더", "Slider"), selection: dialBinding(id)) {
              Text(L("없음", "Nothing")).tag("")
              ForEach(Catalog.params) { Text($0.name).tag($0.id) }
            }
          }
          Section(L("누를 때", "Press")) { ActionEditor(model: model, id: id, fn: false, isDial: true) }
        } else {
          Section(L("누를 때", "Press")) { ActionEditor(model: model, id: id, fn: false, isDial: false) }
          Section(L("Fn을 누른 채로 누를 때", "Press with Fn held")) { ActionEditor(model: model, id: id, fn: true, isDial: false) }
        }
        Section(L("공통", "General")) {
          Stepper(value: Binding(get: { model.mapping.fnDialMultiplier }, set: { model.mapping.fnDialMultiplier = $0; model.changed() }), in: 1...20) {
            Text(L("Fn + 다이얼 배속: \(model.mapping.fnDialMultiplier)×", "Fn + dial speed: \(model.mapping.fnDialMultiplier)×"))
          }
          Toggle(L("다이얼을 누르면 기본값으로 (따로 정한 동작이 없을 때)", "Pressing a dial resets it (unless set above)"),
                 isOn: Binding(get: { model.mapping.dialPressResets }, set: { model.mapping.dialPressResets = $0; model.changed() }))
        }
      }.formStyle(.grouped)
    } else {
      Text(L("위 그림에서 버튼이나 다이얼을 누르세요", "Click a button or dial above"))
        .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  func dialBinding(_ id: Int) -> Binding<String> {
    Binding(get: { model.mapping.param(id) ?? "" }, set: {
      model.mapping.dials[String(id)] = $0.isEmpty ? nil : Mapping.Dial(param: $0, label: nil)
      model.changed()
    })
  }
}

/// Edits the press action of one control (normal or Fn layer).
struct ActionEditor: View {
  @ObservedObject var model: SettingsModel
  let id: Int, fn: Bool, isDial: Bool

  var key: String { String(id) }
  var stored: Mapping.Button? { fn ? model.mapping.fnButtons[key] : model.mapping.buttons[key] }

  var kind: Kind {
    if let b = stored {
      if b.command != nil { return .command }
      if b.preset != nil { return .preset }
      if b.key != nil { return .key }
      return .none
    }
    if fn { return .none }                                   // no Fn entry: falls back to the normal action
    return isDial && model.mapping.dialPressResets ? .reset : .none
  }

  func store(_ b: Mapping.Button?) {
    if fn { model.mapping.fnButtons[key] = b } else { model.mapping.buttons[key] = b }
    model.changed()
  }

  var kinds: [Kind] { isDial ? [.reset, .command, .preset, .key, .none] : [.command, .preset, .key, .none] }

  var body: some View {
    Picker(L("종류", "Type"), selection: Binding(get: { kind }, set: { k in
      switch k {
      case .command: store(.init(command: stored?.command ?? "undo"))
      case .preset: store(.init(preset: stored?.preset ?? model.presets.first ?? ""))
      case .key: store(.init(key: stored?.key ?? "\\"))
      case .reset: store(nil)
      case .none: store(fn ? nil : .init())
      }
    })) { ForEach(kinds) { Text($0.title).tag($0) } }
    if fn && stored == nil { Text(L("비워 두면 Fn 없이 누를 때와 같아요", "Empty = same as without Fn")).font(.caption).foregroundStyle(.secondary) }

    switch kind {
    case .command:
      Picker(L("기능", "Lightroom action"), selection: Binding(get: { stored?.command ?? "" }, set: { store(.init(command: $0)) })) {
        ForEach(Catalog.commands) { Text($0.name).tag($0.id) }
        if let c = stored?.command, !Catalog.commands.contains(where: { $0.id == c }) { Text(c).tag(c) }
      }
    case .preset:
      if model.presets.isEmpty {
        TextField(L("프리셋 이름 (Lightroom에 보이는 그대로)", "Preset name, exactly as in Lightroom"),
                  text: Binding(get: { stored?.preset ?? "" }, set: { store(.init(preset: $0)) }))
        Text(L("Lightroom이 연결돼 있으면 목록에서 고를 수 있어요", "Connect Lightroom to pick from a list")).font(.caption).foregroundStyle(.secondary)
      } else {
        Picker(L("프리셋", "Preset"), selection: Binding(get: { stored?.preset ?? "" }, set: { store(.init(preset: $0)) })) {
          ForEach(model.presets, id: \.self) { Text($0).tag($0) }
          if let p = stored?.preset, !model.presets.contains(p) { Text(p + " ⚠︎").tag(p) }
        }
      }
    case .key:
      Picker(L("키", "Key"), selection: Binding(get: { stored?.key ?? "" }, set: { store(.init(key: $0)) })) {
        ForEach(Catalog.keys, id: \.self) { Text($0).tag($0) }
      }
      Text(L("단축키는 손쉬운 사용 권한이 필요해요. 예: \\ 전/후 비교, G 그리드", "Needs Accessibility permission. e.g. \\ before/after, G grid"))
        .font(.caption).foregroundStyle(.secondary)
    default: EmptyView()
    }
  }
}

/// Owns the window; releases everything when it closes so nothing stays in memory.
final class SettingsWindow: NSObject, NSWindowDelegate {
  private var window: NSWindow?
  private(set) var model: SettingsModel?
  var onClose: () -> Void = {}

  var isLearning: Bool { window != nil && model?.learn == true }

  func show(mapping: Mapping, presets: [String], save: @escaping (Mapping) -> Void) {
    if let window { NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil); return }
    let m = SettingsModel(mapping: mapping)
    m.presets = presets
    m.onSave = save
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 760),
                     styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
    w.title = L("DialBridge 설정 — Lightroom (CC)", "DialBridge Settings — Lightroom (CC)")
    w.isReleasedWhenClosed = false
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
