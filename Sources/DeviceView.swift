import SwiftUI

/// A schematic of the Loupedeck+ face, drawn from simple shapes (no vendor artwork or logo).
/// Coordinates are in a 660 × 260 design space and scale to the view. Labels are the ones printed on the device.
struct DeviceLayout {
  enum Shape { case dial(CGFloat), bigDial, key(CGFloat), dot, wheel(Color), colorKey(Color, Int) }
  struct Part: Identifiable { let id: Int; let label: String; let x: CGFloat; let y: CGFloat; let shape: Shape }

  static let size = CGSize(width: 660, height: 260)
  static let ledColors: [Color] = [.red, .orange, .yellow, .green, Color(red: 0.3, green: 0.85, blue: 0.95), .blue,
                                   Color(red: 0.65, green: 0.4, blue: 1), Color(red: 1, green: 0.3, blue: 0.8)]
  static let keyColors: [Color] = [.red, .yellow, .green, Color(red: 0.3, green: 0.6, blue: 1), Color(red: 0.65, green: 0.4, blue: 1)]

  // Mode keys that only switch what the wheels / five keys do on the device itself.
  static let hueKey = -1, satKey = -2, lumKey = -3, bwKey = -4, customKey = -5

  static func parts(page: Int, colorKeys: Bool) -> [Part] {
    var p: [Part] = []
    func key(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat, w: CGFloat = 34) { p.append(Part(id: id, label: l, x: x, y: y, shape: .key(w))) }
    func dial(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat, r: CGFloat = 15) { p.append(Part(id: id, label: l, x: x, y: y, shape: .dial(r))) }
    func dot(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat) { p.append(Part(id: id, label: l, x: x, y: y, shape: .dot)) }

    key(95, "Undo", 42, 34); key(96, "Redo", 42, 63)
    dot(114, "L1", 42, 93); dot(115, "L2", 42, 116); dot(116, "L3", 42, 139)
    p.append(Part(id: 48, label: "Control Dial", x: 120, y: 110, shape: .bigDial))
    key(65, "– – / Col", 42, 166)
    for (i, name) in ["Shift", "Ctrl", "⌘", "Alt", "Tab"].enumerated() {
      p.append(Part(id: (colorKeys ? 71 : 66) + i, label: name, x: 42 + CGFloat(i) * 38, y: 193, shape: .colorKey(keyColors[i], i + 1)))
    }
    key(92, "Copy", 42, 222); key(93, "Paste", 80, 222); dot(110, "Fn", 118, 222)
    key(49, "C1", 156, 222); key(50, "C2", 194, 222)
    key(customKey, "Custom\nMode", 112, 34, w: 36); key(bwKey, "Clr/BW", 154, 34, w: 36)
    key(hueKey, "Hue", 198, 34, w: 32); key(satKey, "Sat", 198, 63, w: 32); key(lumKey, "Lum", 198, 92, w: 32)
    dial(41, "D1", 192, 140, r: 12)
    dial(46, "Contrast", 252, 160); dial(45, "Clarity", 312, 160); dial(33, "Exposure", 282, 216)
    for i in 0..<8 {
      let x = 238 + CGFloat(i) * 34.6
      dot(80 + i, "P\(i + 1)", x, 27)
      p.append(Part(id: 1 + page * 8 + i, label: "", x: x, y: 72, shape: .wheel(ledColors[i])))
    }
    dot(51, "C3", 342, 130); dot(52, "C4", 376, 130)
    dial(44, "Shadows", 403, 160); dial(40, "Highlights", 462, 160)
    dial(34, "Blacks", 372, 216); dial(35, "Whites", 432, 216); dial(42, "D2", 491, 216, r: 12)
    key(102, "Before\nAfter", 543, 34); key(97, "Screen\nMode", 580, 34); key(88, "Export", 617, 34)
    dial(38, "Temperature", 555, 84); dial(39, "Tint", 613, 84)
    dial(37, "Vibrance", 522, 140); dial(36, "Saturation", 581, 140)
    dot(53, "C5", 543, 190); key(76, "⌃", 580, 190); dot(54, "C6", 617, 190)
    key(78, "‹", 543, 220); key(77, "⌄", 580, 220); key(79, "›", 617, 220)
    return p
  }
}

// Flat illustration: one tone per material, no gloss, no outlines except the selection ring.
private let bodyTone = Color(white: 0.155)
private let keyTone = Color(white: 0.215)
private let knobTone = Color(white: 0.235)
private let slotTone = Color(white: 0.07)
private let labelTone = Color.white.opacity(0.5)
private let keyText = Color.white.opacity(0.82)
private let selectTone = Color(red: 0.36, green: 0.52, blue: 1.0)

struct DeviceView: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    GeometryReader { geo in
      let s = min(geo.size.width / DeviceLayout.size.width, geo.size.height / DeviceLayout.size.height)
      let ox = (geo.size.width - DeviceLayout.size.width * s) / 2, oy = (geo.size.height - DeviceLayout.size.height * s) / 2
      ZStack(alignment: .topLeading) {
        RoundedRectangle(cornerRadius: 22 * s, style: .continuous)
          .fill(bodyTone)
          .frame(width: DeviceLayout.size.width * s, height: DeviceLayout.size.height * s)
          .offset(x: ox, y: oy)
        ForEach(DeviceLayout.parts(page: model.wheelPage, colorKeys: model.colorKeys)) { part in
          control(part, s).position(x: ox + part.x * s, y: oy + part.y * s)
        }
      }
    }
    .aspectRatio(DeviceLayout.size.width / DeviceLayout.size.height, contentMode: .fit)
  }

  func tap(_ part: DeviceLayout.Part) {
    switch part.id {
    case DeviceLayout.hueKey: model.wheelPage = 0
    case DeviceLayout.satKey: model.wheelPage = 1
    case DeviceLayout.lumKey: model.wheelPage = 2
    case DeviceLayout.bwKey: model.wheelPage = 3
    case 65: model.colorKeys.toggle(); model.select(65)
    default: model.select(part.id)
    }
  }

  func isLit(_ id: Int) -> Bool {
    [DeviceLayout.hueKey: 0, DeviceLayout.satKey: 1, DeviceLayout.lumKey: 2, DeviceLayout.bwKey: 3][id] == model.wheelPage
  }

  /// Selection ring drawn just outside the shape.
  func ring<S: InsettableShape>(_ shape: S, _ on: Bool, _ s: CGFloat) -> some View {
    shape.inset(by: -2.2 * s).stroke(on ? selectTone : Color.clear, lineWidth: 1.6 * s)
  }

  @ViewBuilder func control(_ part: DeviceLayout.Part, _ s: CGFloat) -> some View {
    let on = model.selected == part.id
    let label = Font.app(6.4 * s, .medium)
    Group {
      switch part.shape {
      case .key(let w):
        let shape = RoundedRectangle(cornerRadius: 3.5 * s, style: .continuous)
        shape.fill(keyTone)
          .frame(width: w * s, height: 22 * s)
          .overlay(Text(part.label).font(label).foregroundStyle(isLit(part.id) ? Color.white : keyText)
                    .multilineTextAlignment(.center).lineSpacing(-2 * s))
          .overlay(alignment: .top) {
            if isLit(part.id) { Capsule().fill(Color.white.opacity(0.9)).frame(width: 8 * s, height: 1.4 * s).offset(y: 2.5 * s) }
          }
          .overlay(ring(shape, on, s))
      case .colorKey(let c, let n):
        let shape = RoundedRectangle(cornerRadius: 3.5 * s, style: .continuous)
        shape.fill(keyTone)
          .frame(width: 34 * s, height: 22 * s)
          .overlay(VStack(spacing: 2.5 * s) {
            HStack(spacing: 1.5 * s) { ForEach(0..<n, id: \.self) { _ in Capsule().fill(c).frame(width: 3.2 * s, height: 1.2 * s) } }
            Text(part.label).font(label).foregroundStyle(c.opacity(0.95))
          })
          .overlay(ring(shape, on, s))
      case .dial(let r):
        knob(r * s, s)
          .overlay(ring(Circle(), on, s))
          .overlay(alignment: .bottom) {
            Text(part.label).font(label).foregroundStyle(labelTone).fixedSize().offset(y: 10.5 * s)
          }
      case .bigDial:
        knob(30 * s, s, big: true)
          .overlay(ring(Circle(), on, s))
          .overlay(alignment: .bottom) { Text(part.label).font(label).foregroundStyle(labelTone).fixedSize().offset(y: 12 * s) }
      case .dot:
        Circle().fill(keyTone).frame(width: 14 * s, height: 14 * s)
          .overlay(Text(part.label).font(Font.app(5.6 * s, .semibold)).foregroundStyle(keyText))
          .overlay(ring(Circle(), on, s))
      case .wheel(let led):
        let shape = RoundedRectangle(cornerRadius: 3 * s, style: .continuous)
        VStack(spacing: 5 * s) {
          shape.fill(slotTone)
            .frame(width: 14 * s, height: 48 * s)
            .overlay(
              RoundedRectangle(cornerRadius: 2 * s, style: .continuous).fill(knobTone)
                .frame(width: 9 * s, height: 30 * s)
                .overlay(VStack(spacing: 2.2 * s) { ForEach(0..<6, id: \.self) { _ in Rectangle().fill(Color.black.opacity(0.28)).frame(height: 0.6 * s) } }.padding(.horizontal, 1.5 * s))
            )
            .overlay(ring(shape, on, s))
          Circle().fill(led.opacity(0.9)).frame(width: 3 * s, height: 3 * s)
        }.offset(y: 4 * s)
      }
    }
    .contentShape(Rectangle())
    .onTapGesture { tap(part) }
    .onDrop(of: [.plainText], isTargeted: nil) { providers in
      guard part.id > 0, let p = providers.first else { return false }
      _ = p.loadObject(ofClass: NSString.self) { obj, _ in
        if let v = obj as? String { DispatchQueue.main.async { model.assign(v, to: part.id) } }
      }
      return true
    }
    .help(part.id < 0 ? L("기기에서 컬러 휠 페이지를 바꾸는 키입니다. 눌러서 그 페이지를 보세요.", "Switches the color-wheel page on the device. Click to show that page.")
                       : summary(part.id))
  }

  /// Hover text: control name and what it does now.
  func summary(_ id: Int) -> String {
    guard let c = Catalog.control(id) else { return "" }
    var lines = [c.name]
    if c.isDial { lines.append(L("돌리기: ", "Turn: ") + model.describe(model.value(.turn, of: id))) }
    lines.append(L("누르기: ", "Press: ") + model.describe(model.value(.press, of: id)))
    return lines.joined(separator: "\n")
  }

  /// A flat knob: solid cap with a single position mark.
  func knob(_ r: CGFloat, _ s: CGFloat, big: Bool = false) -> some View {
    ZStack {
      Circle().fill(knobTone)
      if big { Circle().fill(Color(white: 0.2)).padding(r * 0.28) }
      Capsule().fill(Color.white.opacity(0.55))
        .frame(width: max(1, (big ? 1.6 : 1.3) * s), height: r * (big ? 0.22 : 0.42))
        .offset(y: -r * (big ? 0.8 : 0.6))
    }.frame(width: r * 2, height: r * 2)
  }
}
