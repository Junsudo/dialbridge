# DialBridge

Use a **Loupedeck+** with **Adobe Lightroom** (the cloud-based Lightroom, not Lightroom Classic) on macOS, with no Loupedeck or Logi Options+ software running.

DialBridge is a tiny menu-bar app (~500 KB, no background polling). It reads the Loupedeck+ over MIDI and drives Lightroom through Lightroom's own external-controller connection.

[한국어 설명은 아래에 있어요.](#한국어)

## Requirements

- macOS 13 or later (Apple Silicon or Intel)
- Adobe Lightroom 9 or later, with **Preferences › Interface › Enable external controllers** turned on (restart Lightroom after turning it on)
- A Loupedeck+ connected over USB
- Quit the Loupedeck app and Logi Options+ / Logi Plugin Service, so two apps don't react to the same dial

## Install

1. Download `DialBridge-x.y.z.zip` from [Releases](../../releases), unzip it, and move `DialBridge.app` to `/Applications`.
2. The app isn't notarized. The first time, right-click it and choose **Open**, or run `xattr -dr com.apple.quarantine /Applications/DialBridge.app`.
3. "LD" appears in the menu bar. The first time it connects, Lightroom asks you to pair. Click **Pair**.
4. Optional: in the menu, turn on **Open at login**.

The Before/After and List buttons send keyboard shortcuts to Lightroom. The first time you press one, macOS asks for **Accessibility** permission. Everything else works without it.

## Default layout

| Control | Action |
|---|---|
| Dials | Exposure, Contrast, Highlights, Shadows, Whites, Blacks, Temperature, Tint, Vibrance, Saturation, Clarity |
| D1 / D2 | Texture / Dehaze |
| Crop dial | Straighten angle |
| HSL dials (Hue / Sat / Lum / B&W) | Color mixer for all 8 colors, plus the B&W mixer |
| Press any dial | Reset that slider to its default |
| 0–5, color keys | Star rating, color label |
| ← → / ↑ ↓ | Previous/next photo / toggle Pick, toggle Reject |
| Undo, Redo, Copy, Paste | Same in Lightroom (Copy/Paste = edit settings) |
| Export | Open the export dialog |
| C1–C6 | Auto tone, Auto WB, B&W, Show clipping, Reset crop, Reset all |
| L1 / L2 / L3 | Rotate left / Rotate right / Zoom to fit |
| Screen mode | Toggle zoom |
| Before/After, List | `\` (before/after), `G` (grid) |
| P1–P8 | Your presets. Empty by default, set them in the mapping file |
| **Fn held** | Dials move 5× faster. ↑↓ rating ±1, ←→ back/forward, L1/L2 flip, L3 zoom to fill, Screen mode 1:1, Export with previous settings, Copy opens the "choose settings" dialog, C1 crop overlay, C2 HDR, C3 show adjusted controls |

## Customize

Menu › **Open mapping file…** opens `~/Library/Application Support/DialBridge/mapping.json`. Edit it, then choose **Reload mapping**. The file starts out with every default. To override a control, give its entry new values. Anything you remove from the file falls back to its default.

```json
{
  "buttons": {
    "80": { "preset": "BW 01 Acros", "label": "P1" },
    "49": { "command": "setAutoTone" },
    "102": { "key": "\\" },
    "54": {}
  },
  "dials": { "41": { "param": "Sharpness", "label": "D1 · Sharpness" } },
  "fnDialMultiplier": 5
}
```

- `command`: any Lightroom controller command, such as `undo`, `rating3`, `nextPhoto`, `toggleBlackAndWhite`, `openExport` or `resetAllDevelopAdjustments`.
- `preset`: the preset name exactly as Lightroom shows it.
- `key`: a single letter or digit, a symbol such as `\`, or one of `space`, `return`, `tab`, `escape`, `delete`, `left`, `right`, `up` or `down`.
- `param`: a develop setting name, such as `Exposure2012`, `Shadows2012`, `HueAdjustmentRed`, `Sharpness` or `Dehaze`.
- An empty object (`{}`) unmaps a button. `null` unmaps a dial.

Control IDs: HSL dials 1–32, main dials 33–48, C1–C6 49–54, ratings 65–70, colors 71–75, arrows 76–79, P1–P8 80–87, Export 88, Copy 92, Paste 93, Undo 95, Redo 96, Screen mode 97, List 100, Before/After 102, Fn 110, L1–L3 114–116. If you press something that has no mapping, the menu shows its ID and it's written to `~/Library/Logs/DialBridge.log`.

## How it works

When "Enable external controllers" is on, Lightroom listens on `ws://127.0.0.1:7682` and accepts JSON messages such as `register`, `increment`/`decrement` (with a parameter name), `setValue`, `getValue` and named commands. DialBridge sends Lightroom's own step size for each dial click. It connects only while Lightroom is running. Dial movement that arrives while it isn't connected is dropped instead of being replayed later.

Build from source: `./build.sh` (Xcode Command Line Tools). `DialBridge --selftest` runs the offline tests and never contacts Lightroom.

Thanks to [loupedeck-lightroom-cc](https://github.com/adamkarnowka/loupedeck-lightroom-cc), which showed how Lightroom's controller connection is used.

Not affiliated with Adobe, Logitech or Loupedeck. Lightroom is a trademark of Adobe. Loupedeck is a trademark of Logitech.

---

## 한국어

Loupedeck+를 **Adobe Lightroom**(클라우드 Lightroom, Classic 아님)에 바로 연결하는 메뉴바 앱이에요. Loupedeck 소프트웨어나 Logi Options+는 필요 없어요.

**준비**
- macOS 13 이상이 필요해요.
- Lightroom › 환경설정 › 인터페이스에서 **외부 컨트롤러 활성화**를 켜고 Lightroom을 재시작하세요.
- Loupedeck 앱과 Logi Options+는 꺼 주세요.

**설치**
1. Releases에서 zip을 받아 `DialBridge.app`을 응용 프로그램 폴더로 옮기세요.
2. 처음 실행할 때는 우클릭 › **열기**를 눌러 주세요.
3. 연결되면 Lightroom에 페어링 창이 떠요. **Pair**를 누르면 돼요.
4. 메뉴에서 **로그인 시 실행**을 켜면 부팅할 때 자동으로 켜져요.

**설정**
- 메뉴 › **매핑 파일 열기…**에서 버튼과 다이얼 동작을 바꾸고, **매핑 다시 불러오기**를 누르세요. 형식은 위 영어 설명과 같아요.
- P1–P8에는 쓰고 싶은 프리셋 이름을 적어 주세요.
- 전/후 비교 버튼과 List 버튼만 **손쉬운 사용** 권한이 필요해요.
- **Fn을 누른 채로** 다이얼을 돌리면 5배로 움직여요.
