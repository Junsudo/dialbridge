import CoreText
import SwiftUI

/// UI typeface: Pretendard (SIL Open Font License 1.1, see Resources/Fonts/OFL.txt), bundled in four weights.
/// Registered for this process only, the first time the settings window draws text; falls back to the system font.
enum AppFont {
  static let available: Bool = {
    guard let urls = Bundle.main.urls(forResourcesWithExtension: "otf", subdirectory: "Fonts"), !urls.isEmpty else { return false }
    for url in urls { CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) }
    return true
  }()

  static func name(_ w: Font.Weight) -> String {
    switch w {
    case .bold, .heavy, .black: return "Pretendard-Bold"
    case .semibold: return "Pretendard-SemiBold"
    case .medium: return "Pretendard-Medium"
    default: return "Pretendard-Regular"
    }
  }
}

extension Font {
  static func app(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    AppFont.available ? .custom(AppFont.name(weight), fixedSize: size) : .system(size: size, weight: weight)
  }
}
