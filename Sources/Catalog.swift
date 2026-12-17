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
    let main = L("다이얼", "Dials"), hsl = L("컬러 휠", "Color wheels")
    let keys = L("버튼", "Buttons"), presets = L("프리셋 버튼", "Preset buttons")
    for (id, ko, en) in [(33, "Exposure 다이얼", "Exposure dial"), (46, "Contrast 다이얼", "Contrast dial"),
                         (40, "Highlights 다이얼", "Highlights dial"), (44, "Shadows 다이얼", "Shadows dial"),
                         (35, "Whites 다이얼", "Whites dial"), (34, "Blacks 다이얼", "Blacks dial"),
                         (38, "Temperature 다이얼", "Temperature dial"), (39, "Tint 다이얼", "Tint dial"),
                         (37, "Vibrance 다이얼", "Vibrance dial"), (36, "Saturation 다이얼", "Saturation dial"),
                         (45, "Clarity 다이얼", "Clarity dial"), (41, "D1 다이얼", "D1 dial"), (42, "D2 다이얼", "D2 dial"),
                         (48, "Control Dial", "Control Dial")] {
      c.append(Control(id: id, name: L(ko, en), isDial: true, group: main))
    }
    for (row, (ko, en)) in [("Hue", "Hue"), ("Sat", "Sat"), ("Lum", "Lum"), ("B&W", "B&W")].enumerated() {
      for (i, col) in colors.enumerated() {
        c.append(Control(id: 1 + row * 8 + i, name: L("\(col.1) 휠 (\(ko) 페이지)", "\(col.0) wheel (\(en) page)"), isDial: true, group: hsl))
      }
    }
    let buttons: [(Int, String)] = [
      (49, "C1"), (50, "C2"), (51, "C3"), (52, "C4"), (53, "C5"), (54, "C6"), (114, "L1"), (115, "L2"), (116, "L3"),
      (65, "– / Col"), (66, "Shift"), (67, "Ctrl"), (68, "⌘"), (69, "Alt"), (70, "Tab"),
      (76, "↑"), (77, "↓"), (78, "←"), (79, "→"), (95, "Undo"), (96, "Redo"), (92, "Copy"), (93, "Paste"),
      (88, "Export"), (97, "Screen Mode"), (102, "Before After"),
    ]
    for (id, label) in buttons { c.append(Control(id: id, name: L("\(label) 버튼", "\(label) button"), isDial: false, group: keys)) }
    for (id, label, ko, en) in [(71, "Shift", "빨강", "red"), (72, "Ctrl", "노랑", "yellow"), (73, "⌘", "초록", "green"),
                                (74, "Alt", "파랑", "blue"), (75, "Tab", "보라", "purple")] {
      c.append(Control(id: id, name: L("\(label) 버튼 (Col 모드 · \(ko))", "\(label) button (Col mode · \(en))"), isDial: false, group: keys))
    }
    for i in 0..<8 { c.append(Control(id: 80 + i, name: L("P\(i + 1) 버튼", "P\(i + 1) button"), isDial: false, group: presets)) }
    return c
  }()

  static func control(_ id: Int) -> Control? { controls.first { $0.id == id } }

  /// Korean names follow Lightroom's own Korean UI.
  static let params: [Item] = {
    var p: [Item] = [
      ("Exposure2012", "노출", "Exposure"), ("Contrast2012", "대비", "Contrast"), ("Highlights2012", "밝은 영역", "Highlights"),
      ("Shadows2012", "어두운 영역", "Shadows"), ("Whites2012", "흰색 계열", "Whites"), ("Blacks2012", "검정 계열", "Blacks"),
      ("Temperature", "색온도", "Temp"), ("Tint", "색조", "Tint"), ("Vibrance", "생동감", "Vibrance"),
      ("Saturation", "채도", "Saturation"), ("Texture", "텍스처", "Texture"), ("Clarity2012", "부분 대비", "Clarity"),
      ("Dehaze", "디헤이즈", "Dehaze"), ("PostCropVignetteAmount", "비네팅", "Vignette"), ("GrainAmount", "그레인", "Grain"),
      ("Sharpness", "선명하게 하기", "Sharpening"), ("LuminanceSmoothing", "노이즈 감소", "Noise reduction"),
      ("ColorNoiseReduction", "색상 노이즈 감소", "Color noise reduction"), ("straightenAngle", "수평 맞추기", "Straighten"),
      ("PerspectiveVertical", "세로 원근", "Vertical"), ("PerspectiveHorizontal", "가로 원근", "Horizontal"),
      ("PerspectiveRotate", "회전", "Rotate"), ("PerspectiveScale", "비율", "Scale"),
      ("LensManualDistortionAmount", "왜곡", "Distortion"),
    ].map { Item(id: $0.0, name: L($0.1, $0.2)) }
    for (kind, ko, en) in [("HueAdjustment", "색상", "Hue"), ("SaturationAdjustment", "채도", "Saturation"),
                           ("LuminanceAdjustment", "광도", "Luminance"), ("GrayMixer", "흑백", "B&W")] {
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
    ("flagPick", "선택 플래그", "Pick"), ("flagReject", "제외 플래그", "Reject"), ("flagUnflag", "플래그 해제", "Unflag"),
    ("flagPickToggle", "선택 플래그 켜기/끄기", "Toggle pick"), ("flagRejectToggle", "제외 플래그 켜기/끄기", "Toggle reject"),
    ("colorLabelRed", "빨강 라벨", "Red label"), ("colorLabelYellow", "노랑 라벨", "Yellow label"),
    ("colorLabelGreen", "초록 라벨", "Green label"), ("colorLabelBlue", "파랑 라벨", "Blue label"),
    ("colorLabelPurple", "보라 라벨", "Purple label"), ("colorLabelNone", "라벨 없음", "No label"),
    ("setAutoTone", "자동 (톤)", "Auto tone"), ("setAutoWhiteBalance", "자동 화이트밸런스", "Auto white balance"),
    ("toggleBlackAndWhite", "흑백 전환", "Black & white"), ("toggleHDR", "HDR 전환", "Toggle HDR"),
    ("showClipping", "클리핑 표시 켜기/끄기", "Show clipping"), ("revealAdjustedControls", "조정한 항목만 보기", "Show adjusted controls"),
    ("copyEditSettings", "편집 설정 복사", "Copy edit settings"), ("showCopyEditSettings", "편집 설정 골라서 복사…", "Choose settings to copy…"),
    ("pasteEditSettings", "편집 설정 붙여넣기", "Paste edit settings"),
    ("resetAllDevelopAdjustments", "모든 보정 초기화", "Reset all adjustments"), ("resetToOpen", "처음 열었을 때로", "Reset to open"),
    ("resetCrop", "자르기 초기화", "Reset crop"), ("cycleCropOverlay", "자르기 오버레이 변경", "Cycle crop overlay"),
    ("rotateAspectRatio", "비율 가로/세로 전환", "Rotate aspect ratio"), ("toggleConstrainAspectRatio", "비율 고정", "Constrain aspect ratio"),
    ("rotateLeft", "왼쪽 회전", "Rotate left"), ("rotateRight", "오른쪽 회전", "Rotate right"),
    ("flipHorizontal", "좌우 반전", "Flip horizontal"), ("flipVertical", "상하 반전", "Flip vertical"),
    ("toggleZoom", "확대/축소 전환", "Toggle zoom"), ("zoomToFit", "화면 맞춤", "Zoom to fit"), ("zoomToFill", "화면 채우기", "Zoom to fill"),
    ("zoomToOneToOne", "100%로 보기", "Zoom 1:1"), ("zoomIn", "확대", "Zoom in"), ("zoomOut", "축소", "Zoom out"),
    ("selectAll", "모두 선택", "Select all"), ("selectNone", "선택 해제", "Select none"), ("duplicatePhoto", "사진 복제", "Duplicate photo"),
    ("openExport", "내보내기…", "Export…"), ("exportWithPrevious", "이전 설정으로 내보내기", "Export with previous"),
    ("editInPhotoshop", "Photoshop에서 편집", "Edit in Photoshop"), ("openHDRMerge", "HDR 병합", "HDR merge"),
    ("openPanoramaMerge", "파노라마 병합", "Panorama merge"), ("showFilters", "필터 보기", "Show filters"),
    ("clearFilters", "필터 해제", "Clear filters"), ("autoRedeye", "적목 자동 보정", "Auto red-eye"),
  ].map { Item(id: $0.0, name: L($0.1, $0.2)) }

  static let keys: [String] = ["\\", "g", "e", "d", "f", "r", "k", "m", "y", "z", "space", "return", "tab", "escape", "delete",
                                "left", "right", "up", "down"] + "abchijlnopqstuvwx0123456789".map(String.init)

  /// Library groups for the settings window, in display order.
  static var commandGroups: [(String, [Item])] {
    let groups: [(String, String, [String])] = [
      ("사진 이동·선택", "Browse & select", ["previousPhoto", "nextPhoto", "goBack", "goForward", "selectAll", "selectNone", "duplicatePhoto"]),
      ("별점·플래그·라벨", "Rate, flag & label", ["rating0", "rating1", "rating2", "rating3", "rating4", "rating5", "ratingIncrease", "ratingDecrease",
        "flagPick", "flagReject", "flagUnflag", "flagPickToggle", "flagRejectToggle",
        "colorLabelRed", "colorLabelYellow", "colorLabelGreen", "colorLabelBlue", "colorLabelPurple", "colorLabelNone"]),
      ("보정", "Edit", ["undo", "redo", "setAutoTone", "setAutoWhiteBalance", "toggleBlackAndWhite", "toggleHDR", "autoRedeye",
        "resetAllDevelopAdjustments", "resetToOpen"]),
      ("자르기·회전", "Crop & rotate", ["resetCrop", "cycleCropOverlay", "rotateAspectRatio", "toggleConstrainAspectRatio",
        "rotateLeft", "rotateRight", "flipHorizontal", "flipVertical"]),
      ("보기", "View", ["toggleZoom", "zoomToFit", "zoomToFill", "zoomToOneToOne", "zoomIn", "zoomOut", "showClipping",
        "revealAdjustedControls", "showFilters", "clearFilters"]),
      ("편집 설정 복사", "Copy settings", ["copyEditSettings", "showCopyEditSettings", "pasteEditSettings"]),
      ("내보내기·기타", "Export & more", ["openExport", "exportWithPrevious", "editInPhotoshop", "openHDRMerge", "openPanoramaMerge"]),
    ]
    return groups.map { g in (L(g.0, g.1), g.2.compactMap { id in commands.first { $0.id == id } }) }
  }

  static func name(param: String) -> String { params.first { $0.id == param }?.name ?? param }
  static func name(command: String) -> String { commands.first { $0.id == command }?.name ?? command }
}
