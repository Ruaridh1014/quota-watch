import AppKit

let app = NSApplication.shared
if let id = Bundle.main.bundleIdentifier,
  let other = NSRunningApplication.runningApplications(withBundleIdentifier: id)
    .first(where: {
      $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated
    }),
  let url = other.bundleURL
{
  NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, _ in exit(0) }
  RunLoop.main.run(until: Date().addingTimeInterval(1))
  exit(0)
}
let controller = CalendarController()
app.setActivationPolicy(.accessory)
app.delegate = controller
app.run()
