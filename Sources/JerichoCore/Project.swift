import Foundation

public func projectFolder(containing directory: URL) -> URL {
  let start = directory.standardizedFileURL
  var folder = start
  while true {
    let git = folder.appending(path: ".git")
    var isDirectory: ObjCBool = false
    if FileManager.default.fileExists(atPath: git.path, isDirectory: &isDirectory) {
      return isDirectory.boolValue ? folder : mainCheckout(ofWorktreeFile: git) ?? folder
    }
    guard folder.path != "/" else { return start }
    folder.deleteLastPathComponent()
  }
}

private func mainCheckout(ofWorktreeFile file: URL) -> URL? {
  guard let text = try? String(contentsOf: file, encoding: .utf8),
    let match = text.firstMatch(of: /^gitdir: (.+)\/\.git\/worktrees\//)
  else { return nil }
  return URL(filePath: String(match.1)).standardizedFileURL
}
