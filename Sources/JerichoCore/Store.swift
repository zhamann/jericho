import Foundation

public struct Folders: Sendable {
  public let home: URL
  public let store: URL
  public let inboxes: [URL]

  public init(environment: [String: String]) {
    if let home = environment["JERICHO_HOME"] {
      self.init(
        home: URL(filePath: home), temporary: URL(filePath: home).appending(path: "temporary"))
    } else {
      self.init(
        home: FileManager.default.homeDirectoryForCurrentUser, temporary: userTemporaryFolder())
    }
  }

  public init(home: URL, temporary: URL) {
    self.home = home
    store = home.appending(path: "Library/Application Support/Jericho")
    inboxes = [store.appending(path: "Inbox"), temporary.appending(path: "Jericho")]
  }
}

private func userTemporaryFolder() -> URL {
  var buffer = [UInt8](repeating: 0, count: Int(PATH_MAX))
  let length = buffer.withUnsafeMutableBytes {
    confstr(_CS_DARWIN_USER_TEMP_DIR, $0.bindMemory(to: CChar.self).baseAddress, $0.count)
  }
  guard length > 1 else { return FileManager.default.temporaryDirectory }
  return URL(filePath: String(decoding: buffer.prefix(length - 1), as: UTF8.self))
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
    let waiting = waitingFiles().compactMap { try? decode(Change.self, from: $0) }
    var list = try saved()
    for change in waiting { list.apply(change) }
    return list
  }

  public func submit(_ change: Change, at date: Date) throws {
    let data = try encoder.encode(change)
    let milliseconds = Int(date.timeIntervalSince1970 * 1000)
    let name = "\(milliseconds)-\(UUID().uuidString).json"
    var failure: (any Error)?
    for inbox in folders.inboxes {
      do {
        try createPrivateFolder(inbox)
        try data.write(to: inbox.appending(path: name), options: .atomic)
        return
      } catch { failure = error }
    }
    throw failure!
  }

  public func commit(_ changes: [Change] = [], at date: Date) throws -> TodoList {
    let files = waitingFiles()
    let before = try saved()
    var list = before
    for file in files {
      guard let change = try? decode(Change.self, from: file) else { continue }
      list.apply(change)
    }
    for change in changes { list.apply(change) }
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
