import Foundation

public struct Folders: Sendable {
  public let home: URL
  public let store: URL
  public let inbox: URL
  public let fallbackInbox: URL

  var inboxes: [URL] { [inbox, fallbackInbox] }

  public init(environment: [String: String]) {
    if let home = environment["JERICHO_HOME"] {
      self.init(
        home: URL(filePath: home), temporary: URL(filePath: home).appending(path: "temporary"))
    } else {
      self.init(
        home: FileManager.default.homeDirectoryForCurrentUser,
        temporary: FileManager.default.temporaryDirectory)
    }
  }

  public init(home: URL, temporary: URL) {
    self.home = home
    store = home.appending(path: "Library/Application Support/Jericho")
    inbox = store.appending(path: "Inbox")
    fallbackInbox = temporary.appending(path: "Jericho")
  }
}

public struct Store: Sendable {
  public static let keepsDoneFor: TimeInterval = 30 * 24 * 60 * 60

  private let folders: Folders
  private var savedList: URL { folders.store.appending(path: "todos.json") }

  public init(folders: Folders) {
    self.folders = folders
  }

  public func openInboxes() throws -> [String] {
    try folders.inboxes.map { inbox in
      try createPrivateFolder(inbox)
      guard let path = realpath(inbox.path, nil) else { throw CocoaError(.fileNoSuchFile) }
      defer { free(path) }
      return String(cString: path)
    }
  }

  public func current() throws -> TodoList {
    var list = try saved()
    list.apply(changes(in: waitingFiles()))
    return list
  }

  public func submit(_ change: Change, at date: Date) throws {
    let data = try encoder.encode(change)
    let milliseconds = Int(date.timeIntervalSince1970 * 1000)
    let name = "\(milliseconds)-\(UUID().uuidString).json"
    func write(to inbox: URL) throws {
      try createPrivateFolder(inbox)
      try data.write(to: inbox.appending(path: name), options: .atomic)
    }
    do { try write(to: folders.inbox) } catch { try write(to: folders.fallbackInbox) }
  }

  public func commit(_ newChanges: [Change] = [], at date: Date) throws -> TodoList {
    let files = waitingFiles()
    let before = try saved()
    var list = before
    list.apply(changes(in: files) + newChanges)
    list.forgetDone(before: date.addingTimeInterval(-Self.keepsDoneFor))
    if list != before {
      try createPrivateFolder(folders.store)
      try encoder.encode(list).write(to: savedList, options: .atomic)
    }
    for file in files { try FileManager.default.removeItem(at: file) }
    return list
  }

  private func saved() throws -> TodoList {
    guard FileManager.default.fileExists(atPath: savedList.path) else { return TodoList() }
    return try decode(TodoList.self, from: savedList)
  }

  private func changes(in files: [URL]) -> [Change] {
    files.compactMap { try? decode(Change.self, from: $0) }
  }

  private func waitingFiles() -> [URL] {
    folders.inboxes
      .flatMap {
        (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil))
          ?? []
      }
      .filter { $0.pathExtension == "json" }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
  }

  private func decode<Value: Decodable>(_ type: Value.Type, from file: URL) throws -> Value {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try decoder.decode(type, from: Data(contentsOf: file))
  }

  private var encoder: JSONEncoder {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return encoder
  }

  private func createPrivateFolder(_ folder: URL) throws {
    try FileManager.default.createDirectory(
      at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
  }
}
