import AppKit
import JerichoCore
import JerichoUI

@main
@MainActor
final class JerichoApp: NSObject, NSApplicationDelegate {
  private let desk = Desk(
    folders: Folders(environment: ProcessInfo.processInfo.environment),
    installation: installation(in: .main))
  private lazy var menu = DeskMenu(desk: desk)
  private lazy var statusItem = NSStatusBar.system.statusItem(
    withLength: NSStatusItem.variableLength)

  static func main() {
    let delegate = JerichoApp()
    NSApplication.shared.delegate = delegate
    withExtendedLifetime(delegate) { NSApplication.shared.run() }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    statusItem.menu = menu.menu
    statusItem.button?.image = Bundle.main.image(forResource: "MenuBarIconTemplate")
    statusItem.button?.imagePosition = .imageLeading
    desk.onChange = { [weak self] in self?.showCount() }
    showCount()
  }

  private func showCount() {
    let count = desk.list.open.count
    statusItem.button?.title = count == 0 ? "" : "\(count)"
    statusItem.button?.setAccessibilityLabel(
      count == 0 ? "Jericho, nothing needs you" : "Jericho, \(count) waiting")
  }
}

@MainActor
private func installation(in bundle: Bundle) -> Desk.Installation? {
  let path = bundle.bundlePath
  guard !path.contains("/AppTranslocation/"), !path.hasPrefix("/Volumes/"),
    let file = bundle.url(forResource: "SKILL", withExtension: "md"),
    let skill = try? Data(contentsOf: file)
  else { return nil }
  return Desk.Installation(
    command: bundle.bundleURL.appending(path: "Contents/Helpers/jericho"), skill: skill)
}
