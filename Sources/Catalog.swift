import Foundation

/// Names shown in the settings window. IDs are Loupedeck+ control IDs; Lightroom names are checked against
/// Lightroom 10's LrAppController.
enum Catalog {
  struct Control: Identifiable, Hashable { let id: Int; let name: String; let isDial: Bool; let group: String }
  struct Item: Identifiable, Hashable { let id: String; let name: String }

  static let colors = [("Red", "빨강"), ("Orange", "주황"), ("Yellow", "노랑"), ("Green", "초록"),
                       ("Aqua", "아쿠아"), ("Blue", "파랑"), ("Purple", "보라"), ("Magenta", "마젠타")]

  static let controls: [Control] = {
    var c: [Control] = []
    let main = L("다이얼", "Dials"), hsl = L("색상 다이얼 (HSL / 흑백)", "Color dials (HSL / B&W)")
    let keys = L("버튼", "Buttons"), presets = L("프리셋 버튼", "Preset buttons")
    for (id, ko, en) in [(33, "노출", "Exposure"), (46, "대비", "Contrast"), (40, "하이라이트", "Highlights"),
                         (44, "섀도", "Shadows"), (35, "화이트", "Whites"), (34, "블랙", "Blacks"),
                         (38, "색온도", "Temperature"), (39, "색조", "Tint"), (37, "생동감", "Vibrance"),
                         (36, "채도", "Saturation"), (45, "부분 대비", "Clarity"), (41, "D1", "D1"), (42, "D2", "D2"),
                         (48, "자르기", "Crop")] {
      c.append(Control(id: id, name: L(ko, en), isDial: true, group: main))
    }
    for (row, (ko, en)) in [("색상", "Hue"), ("채도", "Saturation"), ("광도", "Luminance"), ("흑백", "B&W")].enumerated() {
      for (i, col) in colors.enumerated() {
        c.append(Control(id: 1 + row * 8 + i, name: L("\(ko) · \(col.1)", "\(en) · \(col.0)"), isDial: true, group: hsl))
      }
    }
    let buttons: [(Int, String, String)] = [
      (49, "C1", "C1"), (50, "C2", "C2"), (51, "C3", "C3"), (52, "C4", "C4"), (53, "C5", "C5"), (54, "C6", "C6"),
      (114, "L1", "L1"), (115, "L2", "L2"), (116, "L3", "L3"),
      (65, "– / Col 키", "– / Col key"), (66, "별점 1", "Rating 1"), (67, "별점 2", "Rating 2"), (68, "별점 3", "Rating 3"),
      (69, "별점 4", "Rating 4"), (70, "별점 5", "Rating 5"),
      (71, "빨강 라벨", "Red label"), (72, "노랑 라벨", "Yellow label"), (73, "초록 라벨", "Green label"),
      (74, "파랑 라벨", "Blue label"), (75, "보라 라벨", "Purple label"),
      (76, "↑", "↑"), (77, "↓", "↓"), (78, "←", "←"), (79, "→", "→"),
      (95, "Undo", "Undo"), (96, "Redo", "Redo"), (92, "Copy", "Copy"), (93, "Paste", "Paste"),
      (88, "Export", "Export"), (97, "화면 모드", "Screen mode"), (100, "List", "List"),
      (101, "기본 회전", "Default rotation"), (102, "Before/After", "Before/After"),
    ]
    for (id, ko, en) in buttons { c.append(Control(id: id, name: L(ko, en), isDial: false, group: keys)) }
    for i in 0..<8 { c.append(Control(id: 80 + i, name: "P\(i + 1)", isDial: false, group: presets)) }
    return c
  }()

  static func control(_ id: Int) -> Control? { controls.first { $0.id == id } }

  static let params: [Item] = {
    var p: [Item] = [
      ("Exposure2012", "노출", "Exposure"), ("Contrast2012", "대비", "Contrast"), ("Highlights2012", "하이라이트", "Highlights"),
      ("Shadows2012", "섀도", "Shadows"), ("Whites2012", "화이트", "Whites"), ("Blacks2012", "블랙", "Blacks"),
      ("Temperature", "색온도", "Temperature"), ("Tint", "색조", "Tint"), ("Vibrance", "생동감", "Vibrance"),
      ("Saturation", "채도", "Saturation"), ("Texture", "텍스처", "Texture"), ("Clarity2012", "부분 대비", "Clarity"),
      ("Dehaze", "디헤이즈", "Dehaze"), ("PostCropVignetteAmount", "비네팅", "Vignette"), ("GrainAmount", "그레인", "Grain"),
      ("Sharpness", "선명도", "Sharpening"), ("LuminanceSmoothing", "노이즈 감소", "Noise reduction"),
      ("ColorNoiseReduction", "색상 노이즈 감소", "Color noise reduction"), ("straightenAngle", "수평 보정", "Straighten"),
      ("PerspectiveVertical", "세로 원근", "Vertical perspective"), ("PerspectiveHorizontal", "가로 원근", "Horizontal perspective"),
      ("PerspectiveRotate", "원근 회전", "Perspective rotate"), ("PerspectiveScale", "원근 비율", "Perspective scale"),
      ("LensManualDistortionAmount", "왜곡", "Distortion"),
    ].map { Item(id: $0.0, name: L($0.1, $0.2)) }
    for (kind, ko, en) in [("HueAdjustment", "색상", "Hue"), ("SaturationAdjustment", "채도", "Saturation"),
                           ("LuminanceAdjustment", "광도", "Luminance"), ("GrayMixer", "흑백 믹스", "B&W mix")] {
      for col in colors { p.append(Item(id: kind + col.0, name: L("\(ko) · \(col.1)", "\(en) · \(col.0)"))) }
    }
    return p
  }()

  static let commands: [Item] = [
    ("undo", "실행 취소", "Undo"), ("redo", "다시 실행", "Redo"),
    ("previousPhoto", "이전 사진", "Previous photo"), ("nextPhoto", "다음 사진", "Next photo"),
    ("goBack", "뒤로", "Back"), ("goForward", "앞으로", "Forward"),
    ("rating0", "별점 0", "Rating 0"), ("rating1", "별점 1", "Rating 1"), ("rating2", "별점 2", "Rating 2"),
    ("rating3", "별점 3", "Rating 3"), ("rating4", "별점 4", "Rating 4"), ("rating5", "별점 5", "Rating 5"),
    ("ratingIncrease", "별점 +1", "Rating +1"), ("ratingDecrease", "별점 −1", "Rating −1"),
    ("flagPick", "픽", "Pick"), ("flagReject", "제외", "Reject"), ("flagUnflag", "플래그 해제", "Unflag"),
    ("flagPickToggle", "픽 켜기/끄기", "Toggle pick"), ("flagRejectToggle", "제외 켜기/끄기", "Toggle reject"),
    ("colorLabelRed", "빨강 라벨", "Red label"), ("colorLabelYellow", "노랑 라벨", "Yellow label"),
    ("colorLabelGreen", "초록 라벨", "Green label"), ("colorLabelBlue", "파랑 라벨", "Blue label"),
    ("colorLabelPurple", "보라 라벨", "Purple label"), ("colorLabelNone", "라벨 없음", "No label"),
    ("setAutoTone", "자동 톤", "Auto tone"), ("setAutoWhiteBalance", "자동 화이트밸런스", "Auto white balance"),
    ("toggleBlackAndWhite", "흑백 전환", "Black & white"), ("toggleHDR", "HDR 전환", "Toggle HDR"),
    ("showClipping", "클리핑 표시", "Show clipping"), ("revealAdjustedControls", "조정된 항목 보기", "Show adjusted controls"),
    ("copyEditSettings", "편집 설정 복사", "Copy edit settings"), ("showCopyEditSettings", "복사할 설정 선택", "Choose settings to copy"),
    ("pasteEditSettings", "편집 설정 붙여넣기", "Paste edit settings"),
    ("resetAllDevelopAdjustments", "모든 보정 초기화", "Reset all adjustments"), ("resetToOpen", "열었을 때로 되돌리기", "Reset to open"),
    ("resetCrop", "자르기 초기화", "Reset crop"), ("cycleCropOverlay", "자르기 오버레이 변경", "Cycle crop overlay"),
    ("rotateAspectRatio", "비율 가로/세로 전환", "Rotate aspect ratio"), ("toggleConstrainAspectRatio", "비율 고정", "Constrain aspect ratio"),
    ("rotateLeft", "왼쪽 회전", "Rotate left"), ("rotateRight", "오른쪽 회전", "Rotate right"),
    ("flipHorizontal", "좌우 반전", "Flip horizontal"), ("flipVertical", "상하 반전", "Flip vertical"),
    ("toggleZoom", "줌 전환", "Toggle zoom"), ("zoomToFit", "화면 맞춤", "Zoom to fit"), ("zoomToFill", "화면 채우기", "Zoom to fill"),
    ("zoomToOneToOne", "1:1", "Zoom 1:1"), ("zoomIn", "확대", "Zoom in"), ("zoomOut", "축소", "Zoom out"),
    ("selectAll", "모두 선택", "Select all"), ("selectNone", "선택 해제", "Select none"), ("duplicatePhoto", "사진 복제", "Duplicate photo"),
    ("openExport", "내보내기 창", "Export…"), ("exportWithPrevious", "지난 설정으로 내보내기", "Export with previous"),
    ("editInPhotoshop", "Photoshop에서 편집", "Edit in Photoshop"), ("openHDRMerge", "HDR 병합", "HDR merge"),
    ("openPanoramaMerge", "파노라마 병합", "Panorama merge"), ("showFilters", "필터 보기", "Show filters"),
    ("clearFilters", "필터 해제", "Clear filters"), ("autoRedeye", "적목 자동 보정", "Auto red-eye"),
  ].map { Item(id: $0.0, name: L($0.1, $0.2)) }

  static let keys: [String] = ["\\", "g", "e", "d", "f", "r", "k", "m", "y", "z", "space", "return", "tab", "escape", "delete",
                                "left", "right", "up", "down"] + "abchijlnopqstuvwx0123456789".map(String.init)

  static func name(param: String) -> String { params.first { $0.id == param }?.name ?? param }
  static func name(command: String) -> String { commands.first { $0.id == command }?.name ?? command }
}
