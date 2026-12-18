import SwiftUI

/// The Loupedeck+ face, drawn from shapes (no vendor artwork or logo).
/// Coordinates are control centres in a 660 × 256 design space measured from the hardware; legends are the printed ones.
struct DeviceLayout {
  enum Shape { case knob, bigDial, key, round, wheel(Color), colorKey(Color, Int) }
  struct Part: Identifiable { let id: Int; let label: String; let x: CGFloat; let y: CGFloat; let shape: Shape }

  static let size = CGSize(width: 660, height: 256)
  static let keySize = CGSize(width: 32.6, height: 22)
  static let ledColors: [Color] = [Color(red: 0.95, green: 0.2, blue: 0.2), Color(red: 1, green: 0.55, blue: 0.1), Color(red: 0.98, green: 0.85, blue: 0.2),
                                   Color(red: 0.25, green: 0.85, blue: 0.3), Color(red: 0.3, green: 0.85, blue: 0.95), Color(red: 0.2, green: 0.5, blue: 1),
                                   Color(red: 0.6, green: 0.45, blue: 1), Color(red: 1, green: 0.3, blue: 0.8)]
  static let barColors: [Color] = [Color(red: 0.9, green: 0.2, blue: 0.2), Color(red: 0.95, green: 0.85, blue: 0.2), Color(red: 0.3, green: 0.8, blue: 0.3),
                                   Color(red: 0.25, green: 0.55, blue: 1), Color(red: 0.6, green: 0.45, blue: 1)]
  static let cols: [CGFloat] = [40.7, 79.1, 116.9, 155.3, 193.6]
  static let right: [CGFloat] = [543.1, 581.5, 619.9]
  static func wheelX(_ i: Int) -> CGFloat { 236.7 + 35.0 * CGFloat(i) }

  // Mode keys that only switch what the wheels / five keys do on the device itself.
  static let hueKey = -1, satKey = -2, lumKey = -3, bwKey = -4, customKey = -5
  /// Mode LEDs: (x, y, wheel page that lights it; -1 = never).
  static let modeLEDs: [(CGFloat, CGFloat, Int)] = [(91.9, 34.9, -1), (218.6, 34.9, 0), (218.6, 63.4, 1), (218.6, 91.9, 2)]

  static func parts(page: Int, colorKeys: Bool) -> [Part] {
    var p: [Part] = []
    func key(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat) { p.append(Part(id: id, label: l, x: x, y: y, shape: .key)) }
    func knob(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat) { p.append(Part(id: id, label: l, x: x, y: y, shape: .knob)) }
    func round(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat) { p.append(Part(id: id, label: l, x: x, y: y, shape: .round)) }

    key(95, "Undo", cols[0], 34.9); key(96, "Redo", cols[0], 63.4)
    round(114, "L1", cols[0], 90.1); round(115, "L2", cols[0], 114.0); round(116, "L3", cols[0], 138.4)
    key(65, "– –|Col", cols[0], 165.1)
    for (i, name) in ["Shift", "Ctrl", "⌘", "Alt", "Tab"].enumerated() {
      p.append(Part(id: (colorKeys ? 71 : 66) + i, label: name, x: cols[i], y: 193.1, shape: .colorKey(barColors[i], i + 1)))
    }
    key(92, "Copy", cols[0], 221.6); key(93, "Paste", cols[1], 221.6); round(110, "Fn", cols[2], 221.6)
    key(49, "C1", cols[3], 221.6); key(50, "C2", cols[4], 221.6)
    key(customKey, "Custom\nMode", cols[2], 34.9); key(bwKey, "Clr|BW", cols[3], 34.9)
    key(hueKey, "Hue", cols[4], 34.9); key(satKey, "Sat", cols[4], 63.4); key(lumKey, "Lum", cols[4], 91.9)
    p.append(Part(id: 48, label: "Control Dial", x: 117.5, y: 114.6, shape: .bigDial))
    knob(41, "D1", cols[4], 142.5)
    for i in 0..<8 {
      round(80 + i, "P\(i + 1)", wheelX(i), 30.2)
      p.append(Part(id: 1 + page * 8 + i, label: "", x: wheelX(i), y: 75.6, shape: .wheel(ledColors[i])))
    }
    round(51, "C3", 341.9, 131.4); round(52, "C4", 376.8, 131.4)
    knob(46, "Contrast", 254.7, 162.2); knob(45, "Clarity", 314.0, 162.2); knob(44, "Shadows", 404.7, 162.2); knob(40, "Highlights", 464.6, 162.2)
    knob(33, "Exposure", 283.8, 221.6); knob(34, "Blacks", 375.1, 221.6); knob(35, "Whites", 435.0, 221.6); knob(42, "D2", 494.9, 221.6)
    key(102, "Before\nAfter", right[0], 34.9); key(97, "Screen\nMode", right[1], 34.9); key(88, "Export", right[2], 34.9)
    knob(38, "Temperature", 554.7, 83.2); knob(39, "Tint", 614.6, 83.2)
    knob(37, "Vibrance", 524.5, 142.5); knob(36, "Saturation", 584.4, 142.5)
    round(53, "C5", right[0], 193.1); key(76, "^", right[1], 193.1); round(54, "C6", right[2], 193.1)
    key(78, "<", right[0], 221.6); key(77, "v", right[1], 221.6); key(79, ">", right[2], 221.6)
    return p
  }
}

private func gray(_ w: Double) -> Color { Color(white: w) }
private let legend = Color.white.opacity(0.9)
private let modifierInk = Color(red: 0.24, green: 0.78, blue: 0.94)

/// A circle with a finely scalloped edge, for knob grips.
private struct Scalloped: Shape {
  var bumps = 22
  func path(in rect: CGRect) -> Path {
    var p = Path()
    let c = CGPoint(x: rect.midX, y: rect.midY), r = min(rect.width, rect.height) / 2
    let steps = bumps * 10
    for i in 0...steps {
      let a = CGFloat(i) / CGFloat(steps) * 2 * .pi
      let rr = r * (0.95 + 0.05 * cos(a * CGFloat(bumps)))
      let pt = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
      if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
    }
    p.closeSubpath()
    return p
  }
}

private struct Chevron: Shape {
  let direction: Character
  func path(in r: CGRect) -> Path {
    var p = Path()
    switch direction {
    case "^": p.move(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
    case "v": p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
    case "<": p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
    default: p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
    }
    return p
  }
}

struct DeviceView: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    GeometryReader { geo in
      let s = min(geo.size.width / DeviceLayout.size.width, geo.size.height / DeviceLayout.size.height)
      let w = DeviceLayout.size.width * s, h = DeviceLayout.size.height * s
      let ox = (geo.size.width - w) / 2, oy = (geo.size.height - h) / 2
      ZStack(alignment: .topLeading) {
        chassis(s).frame(width: w, height: h).offset(x: ox, y: oy)
        ForEach(0..<8, id: \.self) { i in
          let c = DeviceLayout.ledColors[i]
          Circle().fill(c).frame(width: 2.8 * s, height: 2.8 * s).shadow(color: c.opacity(0.7), radius: 1.6 * s)
            .position(x: ox + DeviceLayout.wheelX(i) * s, y: oy + 111.6 * s)
        }
        ForEach(0..<DeviceLayout.modeLEDs.count, id: \.self) { i in
          let led = DeviceLayout.modeLEDs[i], lit = led.2 == model.wheelPage
          Circle().fill(lit ? Color.white : gray(0.36)).frame(width: 2.6 * s, height: 2.6 * s)
            .shadow(color: lit ? Color.white.opacity(0.7) : .clear, radius: 1.5 * s)
            .position(x: ox + led.0 * s, y: oy + led.1 * s)
        }
        ForEach(DeviceLayout.parts(page: model.wheelPage, colorKeys: model.colorKeys)) { part in
          control(part, s).position(x: ox + part.x * s, y: oy + part.y * s)
        }
      }
    }
    .aspectRatio(DeviceLayout.size.width / DeviceLayout.size.height, contentMode: .fit)
  }

  /// Matte body: a darker side wall peeking out below, a soft top bevel, and a drop shadow.
  func chassis(_ s: CGFloat) -> some View {
    let shape = RoundedRectangle(cornerRadius: 24 * s, style: .continuous)
    return ZStack {
      shape.fill(gray(0.07)).offset(y: 3 * s).shadow(color: .black.opacity(0.55), radius: 16 * s, y: 9 * s)
      shape.fill(LinearGradient(colors: [gray(0.205), gray(0.16)], startPoint: .top, endPoint: .bottom))
      shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.13), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
    }
  }

  func tap(_ part: DeviceLayout.Part) {
    switch part.id {
    case DeviceLayout.hueKey: model.wheelPage = 0
    case DeviceLayout.satKey: model.wheelPage = 1
    case DeviceLayout.lumKey: model.wheelPage = 2
    case DeviceLayout.bwKey: model.wheelPage = 3
    case DeviceLayout.customKey: break
    case 65: model.colorKeys.toggle(); model.select(65)
    default: model.select(part.id)
    }
  }

  /// The one outline in the drawing: a ring just outside the selected control.
  func ring<S: InsettableShape>(_ shape: S, _ id: Int, _ s: CGFloat) -> some View {
    let on = model.selected == id || model.dropTarget == id
    let hover = id > 0 && model.hover == id
    return shape.inset(by: -2 * s).stroke(on ? Color.white : (hover ? Color.white.opacity(0.4) : Color.clear), lineWidth: (on ? 1.5 : 1) * s)
  }

  /// A key: a lighter bevel rim around a dark cap, like the moulded keys on the hardware.
  func keyCap(_ s: CGFloat) -> some View {
    let size = DeviceLayout.keySize
    return ZStack {
      RoundedRectangle(cornerRadius: 3.6 * s, style: .continuous)
        .fill(LinearGradient(colors: [gray(0.34), gray(0.2)], startPoint: .top, endPoint: .bottom))
      RoundedRectangle(cornerRadius: 2.6 * s, style: .continuous)
        .fill(LinearGradient(colors: [gray(0.115), gray(0.085)], startPoint: .top, endPoint: .bottom))
        .padding(1.3 * s)
    }
    .frame(width: size.width * s, height: size.height * s)
    .shadow(color: .black.opacity(0.35), radius: 1 * s, y: 1 * s)
  }

  @ViewBuilder func keyLegend(_ label: String, _ s: CGFloat) -> some View {
    let font = Font.app(6.9 * s, .regular)
    if label.count == 1, let ch = label.first, "^v<>".contains(ch) {
      let vertical = ch == "^" || ch == "v"
      Chevron(direction: ch).stroke(legend, style: StrokeStyle(lineWidth: 0.9 * s, lineCap: .round, lineJoin: .round))
        .frame(width: (vertical ? 7 : 3.5) * s, height: (vertical ? 3.5 : 7) * s)
    } else if let bar = label.firstIndex(of: "|") {
      // Two legends split by a diagonal, as printed on the Clr/BW and Col keys.
      ZStack {
        Path { p in p.move(to: CGPoint(x: 9 * s, y: 17 * s)); p.addLine(to: CGPoint(x: 23.6 * s, y: 5 * s)) }
          .stroke(legend.opacity(0.8), lineWidth: 0.6 * s)
        Text(String(label[..<bar])).font(font).foregroundStyle(legend).fixedSize().position(x: 10.5 * s, y: 7.6 * s)
        Text(String(label[label.index(after: bar)...])).font(font).foregroundStyle(legend).fixedSize().position(x: 22.4 * s, y: 15 * s)
      }.frame(width: DeviceLayout.keySize.width * s, height: DeviceLayout.keySize.height * s)
    } else {
      Text(label).font(font).foregroundStyle(legend).multilineTextAlignment(.center).lineSpacing(-1.5 * s).fixedSize()
    }
  }

  func knobLabel(_ text: String, _ s: CGFloat) -> some View {
    Text(text).font(.app(6.9 * s, .regular)).foregroundStyle(legend).fixedSize()
  }

  @ViewBuilder func control(_ part: DeviceLayout.Part, _ s: CGFloat) -> some View {
    Group {
      switch part.shape {
      case .key:
        keyCap(s).overlay(keyLegend(part.label, s))
          .overlay(ring(RoundedRectangle(cornerRadius: 3.6 * s, style: .continuous), part.id, s))
      case .colorKey(let c, let n):
        keyCap(s)
          .overlay(alignment: .top) {
            HStack(spacing: 1.4 * s) { ForEach(0..<n, id: \.self) { _ in Rectangle().fill(c).frame(height: 1.3 * s) } }
              .frame(width: 20 * s).offset(y: 5 * s)
          }
          .overlay(Text(part.label).font(.app(6.9 * s, .regular)).foregroundStyle(n == 1 ? c : modifierInk).offset(y: 2.6 * s))
          .overlay(ring(RoundedRectangle(cornerRadius: 3.6 * s, style: .continuous), part.id, s))
      case .round:
        let held = part.id == 110 && model.showFn
        ZStack {
          Circle().fill(LinearGradient(colors: [gray(0.34), gray(0.2)], startPoint: .top, endPoint: .bottom))
          Circle().fill(held ? gray(0.8) : gray(0.1)).padding(1.2 * s)
          Text(part.label).font(.app(5.9 * s, .regular)).foregroundStyle(held ? Color.black : legend)
        }
        .frame(width: 14.5 * s, height: 14.5 * s)
        .overlay(ring(Circle(), part.id, s))
      case .knob:
        knob(23.5 * s, s).overlay(ring(Circle(), part.id, s))
          .overlay(alignment: .center) { knobLabel(part.label, s).offset(y: 19.8 * s) }
      case .bigDial:
        dial(56 * s, s).overlay(ring(Circle(), part.id, s))
          .overlay(alignment: .center) { knobLabel(part.label, s).offset(y: 37.8 * s) }
      case .wheel:
        let slot = RoundedRectangle(cornerRadius: 2.4 * s, style: .continuous)
        ZStack {
          slot.fill(LinearGradient(colors: [gray(0.03), gray(0.1)], startPoint: .top, endPoint: .bottom))
          RoundedRectangle(cornerRadius: 2 * s, style: .continuous)
            .fill(LinearGradient(colors: [gray(0.16), gray(0.44), gray(0.16)], startPoint: .leading, endPoint: .trailing))
            .overlay(VStack(spacing: 2.6 * s) { ForEach(0..<5, id: \.self) { _ in Rectangle().fill(Color.black.opacity(0.45)).frame(height: 0.6 * s) } })
            .overlay(LinearGradient(colors: [.black.opacity(0.4), .clear, .black.opacity(0.4)], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 2 * s, style: .continuous))
            .frame(width: 11.6 * s, height: 20 * s)
            .offset(y: -4.1 * s)
        }
        .frame(width: 12.8 * s, height: 56 * s)
        .overlay(ring(slot, part.id, s))
      }
    }
    .contentShape(Rectangle())
    .onTapGesture { tap(part) }
    .onHover { inside in if inside { model.hover = part.id } else if model.hover == part.id { model.hover = nil } }
    .onDrop(of: [.plainText], isTargeted: Binding(get: { model.dropTarget == part.id },
                                                  set: { if $0 { model.dropTarget = part.id } else if model.dropTarget == part.id { model.dropTarget = nil } })) { providers in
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

  /// Small knob: dark well, scalloped grip, slightly domed cap.
  func knob(_ d: CGFloat, _ s: CGFloat) -> some View {
    ZStack {
      Circle().fill(gray(0.06)).shadow(color: .black.opacity(0.5), radius: 2 * s, y: 2 * s)
      Scalloped().fill(LinearGradient(colors: [gray(0.38), gray(0.16)], startPoint: .top, endPoint: .bottom)).padding(d * 0.03)
      Circle().fill(RadialGradient(colors: [gray(0.3), gray(0.17)], center: UnitPoint(x: 0.4, y: 0.3), startRadius: 0, endRadius: d * 0.5))
        .padding(d * 0.17)
      Circle().strokeBorder(LinearGradient(colors: [Color.white.opacity(0.16), .clear], startPoint: .top, endPoint: .center), lineWidth: 0.6 * s)
        .padding(d * 0.17)
    }.frame(width: d, height: d)
  }

  /// Control Dial: spun-metal cap inside a dark ring.
  func dial(_ d: CGFloat, _ s: CGFloat) -> some View {
    let metal = [gray(0.12), gray(0.34), gray(0.12), gray(0.3), gray(0.12), gray(0.34), gray(0.12), gray(0.3), gray(0.12)]
    return ZStack {
      Circle().fill(gray(0.05)).shadow(color: .black.opacity(0.55), radius: 3 * s, y: 3 * s)
      Circle().fill(AngularGradient(colors: metal, center: .center)).padding(d * 0.055)
      ForEach(1..<5, id: \.self) { i in Circle().stroke(Color.white.opacity(0.045), lineWidth: 0.5 * s).padding(d * 0.055 + CGFloat(i) * 4.6 * s) }
      Circle().strokeBorder(Color.black.opacity(0.6), lineWidth: 1 * s).padding(d * 0.055)
    }.frame(width: d, height: d)
  }
}
