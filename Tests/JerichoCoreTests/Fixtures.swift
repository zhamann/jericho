import Foundation

@testable import JerichoCore

let noon = Date(timeIntervalSince1970: 1_800_000_000)

struct TemporaryHome: ~Copyable {
  let url: URL
  var folders: Folders { Folders(home: url, temporary: url.appending(path: "temporary")) }

  init() throws {
    url = FileManager.default.temporaryDirectory.appending(path: "jericho-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  }

  deinit { try? FileManager.default.removeItem(at: url) }

  func write(_ text: String, to path: String, executable: Bool = false) throws {
    let file = url.appending(path: path)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file)
    if executable {
      try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
    }
  }
}
