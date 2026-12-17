import SwiftUI

/// A schematic of the Loupedeck+ face, drawn from simple shapes (no vendor artwork).
/// Coordinates are in a 660 × 260 design space and scale to the view.
struct DeviceLayout {
  enum Shape { case dial(CGFloat), key(CGFloat, CGFloat), dot, wheel(Color), colorKey(Color, Int) }
  struct Part: Identifiable { let id: Int; let label: String; let x: CGFloat; let y: CGFloat; let shape: Shape }

  static let size = CGSize(width: 660, height: 260)

  /// `page` 0…3 = Hue / Saturation / Luminance / B&W page of the eight scroll wheels.
  static let ledColors: [Color] = [.red, .orange, .yellow, .green, Color(red: 0.3, green: 0.85, blue: 0.9), .blue, .purple, Color(red: 1, green: 0.3, blue: 0.8)]

  /// `colorKeys` true = the five keys act as color labels, false = star ratings.
  static func parts(page: Int, colorKeys: Bool = false) -> [Part] {
    var p: [Part] = []
    func key(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat, w: CGFloat = 34) { p.append(Part(id: id, label: l, x: x, y: y, shape: .key(w, 24))) }
    func dial(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat, r: CGFloat = 15) { p.append(Part(id: id, label: l, x: x, y: y, shape: .dial(r))) }
    func dot(_ id: Int, _ l: String, _ x: CGFloat, _ y: CGFloat) { p.append(Part(id: id, label: l, x: x, y: y, shape: .dot)) }

    key(95, "Undo", 42, 34); key(96, "Redo", 42, 63)
    dot(114, "L1", 42, 92); dot(115, "L2", 42, 115); dot(116, "L3", 42, 138)
    dial(48, L("컨트롤", "Control"), 118, 112, r: 30)
    key(65, "– / Col", 42, 166)
    let keyColors: [Color] = [.red, .yellow, .green, .blue, .purple]
    for i in 0..<5 {
      p.append(Part(id: (colorKeys ? 71 : 66) + i, label: colorKeys ? "" : String(repeating: "★", count: i + 1),
                    x: 42 + CGFloat(i) * 38, y: 193, shape: .colorKey(keyColors[i], i + 1)))
    }
    key(92, "Copy", 42, 222)
    key(93, "Paste", 80, 222)
    dot(110, "Fn", 118, 222)
    key(49, "C1", 156, 222); key(50, "C2", 194, 222)
    key(117, L("커스텀", "Custom"), 112, 34, w: 38)
    key(97 + 1000, "Clr/BW", 155, 34, w: 40)
    key(98, "Hue", 199, 34, w: 32); key(99, "Sat", 199, 63, w: 32); key(99 + 1000, "Lum", 199, 92, w: 32)
    dial(41, "D1", 192, 140, r: 13)
    dial(46, L("대비", "Contrast"), 252, 160); dial(45, L("부분 대비", "Clarity"), 312, 160)
    dial(33, L("노출", "Exposure"), 282, 218)
    for i in 0..<8 {
      let x = 237 + CGFloat(i) * 34.6
      dot(80 + i, "P\(i + 1)", x, 28)
      p.append(Part(id: 1 + page * 8 + i, label: "", x: x, y: 72, shape: .wheel(ledColors[i])))
    }
    dot(51, "C3", 341, 130); dot(52, "C4", 375, 130)
    dial(44, L("섀도", "Shadows"), 403, 160); dial(40, L("하이라이트", "Highlights"), 462, 160)
    dial(34, L("블랙", "Blacks"), 372, 218); dial(35, L("화이트", "Whites"), 432, 218); dial(42, "D2", 491, 218, r: 13)
    key(102, "Before/After", 542, 34, w: 34); key(97, L("화면", "Screen"), 580, 34); key(88, "Export", 617, 34)
    dial(38, L("색온도", "Temp"), 553, 82); dial(39, L("색조", "Tint"), 611, 82)
    dial(37, L("생동감", "Vibrance"), 521, 140); dial(36, L("채도", "Saturation"), 580, 140)
    dot(53, "C5", 542, 190); key(76, "↑", 580, 190); dot(54, "C6", 617, 190)
    key(78, "←", 542, 220); key(77, "↓", 580, 220); key(79, "→", 617, 220)
    return p.filter { $0.x > 0 }
  }
}

struct DeviceView: View {
  @ObservedObject var model: SettingsModel

  var body: some View {
    VStack(spacing: 6) {
      Picker(L("색상 휠 페이지", "Color wheel page"), selection: $model.wheelPage) {
        Text(L("색상", "Hue")).tag(0); Text(L("채도", "Saturation")).tag(1)
        Text(L("광도", "Luminance")).tag(2); Text(L("흑백", "B&W")).tag(3)
      }.pickerStyle(.segmented).frame(maxWidth: 380)
      Picker(L("다섯 키", "Five keys"), selection: $model.colorKeys) {
        Text(L("별점", "Ratings")).tag(false); Text(L("색 라벨", "Color labels")).tag(true)
      }.pickerStyle(.segmented).frame(maxWidth: 220)
      GeometryReader { geo in
        let s = min(geo.size.width / DeviceLayout.size.width, geo.size.height / DeviceLayout.size.height)
        let ox = (geo.size.width - DeviceLayout.size.width * s) / 2, oy = (geo.size.height - DeviceLayout.size.height * s) / 2
        ZStack(alignment: .topLeading) {
          RoundedRectangle(cornerRadius: 26 * s).fill(Color(nsColor: .controlBackgroundColor))
            .overlay(RoundedRectangle(cornerRadius: 26 * s).stroke(Color.secondary.opacity(0.5), lineWidth: 1.5))
            .frame(width: DeviceLayout.size.width * s, height: DeviceLayout.size.height * s)
            .offset(x: ox, y: oy)
          ForEach(DeviceLayout.parts(page: model.wheelPage, colorKeys: model.colorKeys)) { part in
            control(part, s).position(x: ox + part.x * s, y: oy + part.y * s)
          }
        }
      }
      .aspectRatio(DeviceLayout.size.width / DeviceLayout.size.height, contentMode: .fit)
    }
  }

  @ViewBuilder func control(_ part: DeviceLayout.Part, _ s: CGFloat) -> some View {
    let known = Catalog.control(part.id) != nil
    let selected = model.selected == part.id
    let stroke = selected ? Color.accentColor : Color.secondary.opacity(known ? 0.8 : 0.3)
    let fill = selected ? Color.accentColor.opacity(0.25) : Color.clear
    let font = Font.system(size: max(7, 8 * s))
    Group {
      switch part.shape {
      case .dial(let r):
        VStack(spacing: 2 * s) {
          Circle().fill(fill).overlay(Circle().stroke(stroke, lineWidth: selected ? 2.5 : 1.2)).frame(width: r * 2 * s, height: r * 2 * s)
          Text(part.label).font(font).foregroundStyle(.secondary).fixedSize()
        }.offset(y: 5 * s)
      case .key(let w, let h):
        RoundedRectangle(cornerRadius: 4 * s).fill(fill).overlay(RoundedRectangle(cornerRadius: 4 * s).stroke(stroke, lineWidth: selected ? 2.5 : 1.2))
          .frame(width: w * s, height: h * s)
          .overlay(Text(part.label).font(font).foregroundStyle(known ? .primary : .secondary).lineLimit(2).multilineTextAlignment(.center).padding(1))
      case .dot:
        Circle().fill(fill).overlay(Circle().stroke(stroke, lineWidth: selected ? 2.5 : 1.2)).frame(width: 16 * s, height: 16 * s)
          .overlay(Text(part.label).font(.system(size: max(6, 6.5 * s))))
      case .colorKey(let c, let n):
        RoundedRectangle(cornerRadius: 4 * s).fill(fill).overlay(RoundedRectangle(cornerRadius: 4 * s).stroke(stroke, lineWidth: selected ? 2.5 : 1.2))
          .frame(width: 34 * s, height: 24 * s)
          .overlay(VStack(spacing: 2 * s) {
            HStack(spacing: 1.5 * s) { ForEach(0..<n, id: \.self) { _ in Rectangle().fill(c).frame(width: 4 * s, height: 1.5 * s) } }
            if !part.label.isEmpty { Text(part.label).font(.system(size: max(5, 5.5 * s))).foregroundStyle(.primary) }
          })
      case .wheel(let led):
        RoundedRectangle(cornerRadius: 3 * s).fill(fill).overlay(RoundedRectangle(cornerRadius: 3 * s).stroke(stroke, lineWidth: selected ? 2.5 : 1.2))
          .frame(width: 14 * s, height: 56 * s)
          .overlay(VStack(spacing: 2 * s) { ForEach(0..<8, id: \.self) { _ in Rectangle().fill(stroke.opacity(0.5)).frame(width: 8 * s, height: 1) } })
          .overlay(Circle().fill(led).frame(width: 4 * s, height: 4 * s).offset(y: 35 * s))
      }
    }
    .contentShape(Rectangle())
    .onTapGesture { if known { model.selected = part.id } }
    .help(Catalog.control(part.id)?.name ?? L("이 버튼은 Lightroom에 쓸 기능이 없어요", "Not used"))
  }
}
