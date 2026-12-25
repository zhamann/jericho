import AppKit
import JerichoCore
import ServiceManagement

@MainActor
public final class Desk {
  public struct Installation {
    let command: URL
    let skill: Data

    public init(command: URL, skill: Data) {
      self.command = command
      self.skill = skill
    }
  }

  public private(set) var list = TodoList() {
    didSet { onChange() }
  }
  public private(set) var problem: String?
  public var onChange: () -> Void = {}

  let installation: Installation?
  private let folders: Folders
  private let store: Store
  private let connection: Connection
  private var watcher: FolderWatcher?

  public init(folders: Folders, installation: Installation?) {
    self.folders = folders
    self.installation = installation
    store = Store(folders: folders)
    connection = Connection(home: folders.home)
    refresh()
    do {
      watcher = FolderWatcher(paths: try store.openInboxes()) { [weak self] in self?.refresh() }
      if isConnected { try connect() }
    } catch { problem = error.localizedDescription }
  }

  func add(_ title: String) throws {
    try commit(.add(Todo(title: title, createdAt: Date())))
  }

  func finish(_ todo: Todo) throws {
    try commit(.complete(id: todo.id, at: Date()))
  }

  func reopen(_ todo: Todo) throws {
    try commit(.reopen(id: todo.id))
  }

  func resumption(after todos: [Todo]) -> Resumption {
    Resumption(after: todos, home: folders.home)
  }

  func resume(after todos: [Todo]) async -> Bool {
    switch resumption(after: todos) {
    case .run(let executable, let arguments):
      return await succeeds(executable, arguments)
    case .terminal(let script):
      return openInTerminal(script)
    case .copy:
      return false
    }
  }

  var isConnected: Bool { connection.isConnected }

  func connect() throws {
    guard let installation else { return }
    try connection.connect(command: installation.command, skill: installation.skill)
  }

  func disconnect() throws {
    try connection.disconnect()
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

  private func commit(_ changes: Change...) throws {
    list = try store.commit(changes, at: Date())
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
