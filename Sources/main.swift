import Cocoa

if CommandLine.arguments.contains("--selftest") { exit(SelfTest.run() ? 0 : 1) }

// Developer aid: renders the settings window to a PNG without touching MIDI or Lightroom.
//   DialBridge --render-settings out.png [controlID] [--fn]
if let i = CommandLine.arguments.firstIndex(of: "--render-settings"), i + 1 < CommandLine.arguments.count {
  let out = URL(fileURLWithPath: CommandLine.arguments[i + 1])
  let app = NSApplication.shared
  app.setActivationPolicy(.accessory)
  let s = SettingsWindow()
  s.show(mapping: .defaults, presets: ["BW 01 Acros", "Classic Chrome"], inBackground: true) { _ in }
  if CommandLine.arguments.contains("--fn") { s.model?.showFn = true }
  if let h = CommandLine.arguments.firstIndex(of: "--hover"), h + 1 < CommandLine.arguments.count { s.model?.hover = Int(CommandLine.arguments[h + 1]) }
  if let h = CommandLine.arguments.firstIndex(of: "--search"), h + 1 < CommandLine.arguments.count { s.model?.renderSearch = CommandLine.arguments[h + 1] }
  if i + 2 < CommandLine.arguments.count, let id = Int(CommandLine.arguments[i + 2]) { s.model?.select(id) }
  s.model?.deviceStatus = "● Loupedeck+"; s.model?.lightroomStatus = "● Lightroom 10.0.1"
  DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
    if let v = NSApp.windows.first(where: { $0.isVisible })?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
      v.cacheDisplay(in: v.bounds, to: rep)
      try? rep.representation(using: .png, properties: [:])?.write(to: out)
    }
    exit(0)
  }
  app.run()
}

let app = NSApplication.shared
if NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "").count > 1 { exit(0) }
app.setActivationPolicy(.accessory)
let controller = AppController()
app.delegate = controller
app.run()
