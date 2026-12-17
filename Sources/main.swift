import Cocoa

if CommandLine.arguments.contains("--selftest") { exit(SelfTest.run() ? 0 : 1) }

let app = NSApplication.shared
if NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "").count > 1 { exit(0) }
app.setActivationPolicy(.accessory)
let controller = AppController()
app.delegate = controller
app.run()
