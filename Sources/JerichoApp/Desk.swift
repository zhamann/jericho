import AppKit
import JerichoCore
import ServiceManagement

@MainActor
final class Desk {
  struct Installation {
    let command: URL
    let skill: Data
  }

  private(set) var list = TodoList() {
    didSet { onChange() }
  }
  private(set) var problem: String?
  var onChange: () -> Void = {}

  let installation: Installation?
  private let folders: Folders
  private let store: Store
  let connection: Connection
  private var watcher: FolderWatcher?

  init(folders: Folders, installation: Installation?) {
    self.folders = folders
    self.installation = installation
    store = Store(folders: folders)
    connection = Connection(home: folders.home)
    refresh()
    do {
      watcher = try FolderWatcher(paths: store.openInboxes()) { [weak self] in self?.refresh() }
      if connection.isConnected { try connect() }
    } catch { problem = error.localizedDescription }
  }

  func commit(_ changes: Change...) throws {
    list = try store.commit(changes, at: Date())
  }

  func resumption(after todos: [Todo]) -> Resumption {
    Resumption(after: todos, home: folders.home)
  }

  func resume(_ resumption: Resumption) async -> Bool {
    switch resumption {
    case .run(let executable, let arguments):
      return await succeeds(executable, arguments)
    case .terminal(let script):
      return openInTerminal(script)
    case .copy:
      return false
    }
  }

  func connect() throws {
    guard let installation else { return }
    try connection.connect(command: installation.command, skill: installation.skill)
  }

  var opensAtLogin: Bool { SMAppService.mainApp.status == .enabled }

  func setOpensAtLogin(_ opens: Bool) throws {
    if opens {
      try SMAppService.mainApp.register()
    } else {
      try SMAppService.mainApp.unregister()
    }
  }

  private func refresh() {
    do {
      try commit()
      problem = nil
    } catch { problem = error.localizedDescription }
  }

  private func openInTerminal(_ script: String) -> Bool {
    let file = folders.store.appending(path: "Resume \(UUID().uuidString).command")
    let isWritten = FileManager.default.createFile(
      atPath: file.path, contents: Data(script.utf8), attributes: [.posixPermissions: 0o700])
    return isWritten && NSWorkspace.shared.open(file)
  }
}

private func succeeds(_ executable: URL, _ arguments: [String]) async -> Bool {
  await withCheckedContinuation { continuation in
    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    process.terminationHandler = { continuation.resume(returning: $0.terminationStatus == 0) }
    do { try process.run() } catch { continuation.resume(returning: false) }
  }
}
