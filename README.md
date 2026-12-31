# DialBridge

> ### ⚠️ For **Adobe Lightroom CC** (the cloud-based "Lightroom") only. **Lightroom Classic is NOT supported.**
> ### ⚠️ **Adobe Lightroom CC**(클라우드 Lightroom) 전용이에요. **Lightroom Classic에서는 동작하지 않아요.**

Use a **Loupedeck+** with Lightroom CC on macOS. You don't need the Loupedeck app or Logi Options+.

DialBridge is a tiny menu-bar app (5 MB download, mostly the bundled font; no background polling). It reads the Loupedeck+ over MIDI and drives Lightroom through Lightroom's own external-controller connection.

[한국어 설명은 아래에 있어요.](#한국어)

## Requirements

- macOS 13 or later (Apple Silicon or Intel)
- Adobe **Lightroom CC** (cloud Lightroom) 9 or later, not Lightroom Classic, with **Preferences › Interface › Enable external controllers** turned on (restart Lightroom after turning it on)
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
| P1–P8 | Your presets. Empty by default, set them in Settings |
| **Fn held** | Dials move 5× faster. ↑↓ rating ±1, ←→ back/forward, L1/L2 flip, L3 zoom to fill, Screen mode 1:1, Export with previous settings, Copy opens the "choose settings" dialog, C1 crop overlay, C2 HDR, C3 show adjusted controls |

## Customize

Menu › **Settings…** shows a drawing of the Loupedeck+. Click a button or dial, or just press it on the device, and choose what it does: a Lightroom action, a preset, a keyboard shortcut, or nothing. You can set a separate action for when Fn is held. Changes are saved and applied right away, and **Undo** takes them back. While the Settings window is in front, the device only selects controls in the picture; switch to Lightroom and it works as usual.

If you'd rather edit the file directly, Menu › **Open mapping file…** opens `~/Library/Application Support/DialBridge/mapping.json`. Edit it, then choose **Reload mapping**. The file starts out with every default. To override a control, give its entry new values. Anything you remove from the file falls back to its default. If the file has a mistake in it, DialBridge uses the defaults and keeps a copy of yours as `mapping-broken.json`.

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
- An empty object (`{}`) unmaps a button. `null` unmaps a dial, or makes a Fn button (`fnButtons`) do the same as without Fn.

Control IDs: HSL dials 1–32, main dials 33–48, C1–C6 49–54, ratings 65–70, colors 71–75, arrows 76–79, P1–P8 80–87, Export 88, Copy 92, Paste 93, Undo 95, Redo 96, Screen mode 97, List 100, Before/After 102, Fn 110, L1–L3 114–116. If you press something that has no mapping, the menu shows its ID and it's written to `~/Library/Logs/DialBridge.log`.

## How it works

When "Enable external controllers" is on, Lightroom listens on `ws://127.0.0.1:7682` and accepts JSON messages such as `register`, `increment`/`decrement` (with a parameter name), `setValue`, `getValue` and named commands. DialBridge sends Lightroom's own step size for each dial click. It connects only while Lightroom is running. Dial movement that arrives while it isn't connected is dropped instead of being replayed later.

Build from source: `./build.sh` (Xcode Command Line Tools). `DialBridge --selftest` runs the offline tests against a stand-in server and never contacts Lightroom.

## Where this comes from

- **Lightroom connection:** Lightroom CC ships with its own external-controller connection, which Adobe added for hardware controllers. The way to talk to it (`register`, `increment`, `decrement` and so on) was learned from the open-source [loupedeck-lightroom-cc](https://github.com/adamkarnowka/loupedeck-lightroom-cc) plugin by Adam Karnowka (MIT). No code from it is copied here.
- **Lightroom action names** (`undo`, `rating3`, `toggleBlackAndWhite` and so on) are the names Lightroom CC accepts over that connection.
- **Loupedeck+ control numbers** are the standard USB MIDI messages the device sends. They were read from the device's own MIDI output. Control names follow the Loupedeck+ user manual.
- **The input side** started as a personal prototype that read the Loupedeck+ over MIDI and was rewritten for this project.
- **The device drawing** in the settings window is drawn from simple shapes. It is not a Logitech or Loupedeck image.
- **Typeface:** the settings window uses [Pretendard](https://github.com/orioncactus/pretendard) 1.3.9 by Kil Hyung-jin, bundled under the SIL Open Font License 1.1 (`Resources/Fonts/OFL.txt`).

## Legal

DialBridge is an independent, unofficial project. It is not affiliated with, endorsed by, or sponsored by Logitech, Loupedeck or Adobe. "Loupedeck" and "Loupedeck+" are trademarks of Logitech. "Adobe" and "Lightroom" are trademarks of Adobe. These names are used only to say what hardware and software DialBridge works with. The project contains no Logitech, Loupedeck or Adobe code, logos, images or files. It talks only to the device's standard MIDI output and to Lightroom's own controller connection on your Mac. Use it at your own risk. See [LICENSE](LICENSE) (MIT).

---

## 한국어

**Lightroom CC(클라우드 Lightroom) 전용이에요. Lightroom Classic에서는 동작하지 않아요.**

Loupedeck+를 Lightroom CC에 바로 연결하는 메뉴바 앱이에요. Loupedeck 앱이나 Logi Options+는 필요 없어요.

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
- 메뉴 › **설정…**을 열면 Loupedeck+ 그림이 나와요. 버튼이나 다이얼을 클릭하거나 기기에서 직접 누르고, 원하는 동작을 고르세요. 고를 수 있는 건 Lightroom 기능, 프리셋, 단축키, 없음이에요. Fn을 누른 채로 쓸 동작도 따로 정할 수 있어요.
- 바꾼 내용은 바로 저장되고, **실행 취소**로 되돌릴 수 있어요. 설정 창이 앞에 있는 동안에는 기기를 눌러도 Lightroom에 보내지 않아요.
- P1–P8에는 쓰고 싶은 프리셋을 설정에서 지정해 주세요.
- 페어링 창에서 거절했거나 연결이 안 되면 메뉴에서 **Lightroom 다시 연결**을 누르세요.
- 전/후 비교 버튼과 List 버튼만 **손쉬운 사용** 권한이 필요해요.
- **Fn을 누른 채로** 다이얼을 돌리면 5배로 움직여요.

**출처와 법적 고지**
- Lightroom 연결 방식은 [loupedeck-lightroom-cc](https://github.com/adamkarnowka/loupedeck-lightroom-cc)(MIT)를 보고 알게 됐어요. 그 코드는 가져오지 않았어요.
- 버튼 번호는 기기가 보내는 표준 MIDI 신호예요.
- 설정 창의 기기 그림은 직접 그렸어요.
- 글꼴은 [Pretendard](https://github.com/orioncactus/pretendard)(SIL Open Font License 1.1)를 넣었어요.
- 로지텍·Loupedeck·어도비와 관계없는 비공식 프로젝트예요. 각 상표는 해당 회사 소유이고, 어느 회사의 코드·로고·이미지도 들어 있지 않아요.
