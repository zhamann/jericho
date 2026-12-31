import Foundation

public enum Resumption: Equatable, Sendable {
  case run(executable: URL, arguments: [String])
  case terminal(script: String)
  case copy

  public init(after todos: [Todo], home: URL) {
    guard let origin = todos.first?.origin, let session = origin.session else {
      self = .copy
      return
    }
    let id = session.id.rawValue
    let message = todos.resumeMessage
    let t3 = home.appending(path: ".t3/bin/t3")
    switch session.agent {
    case .t3 where FileManager.default.isExecutableFile(atPath: t3.path):
      self = .run(executable: t3, arguments: ["thread", "send", id, message])
    case .codex:
      self = .terminal(
        script: script(in: origin.directory, running: ["codex", "resume", id, message]))
    case .claude where !isOpenInClaude(id, home: home):
      self = .terminal(
        script: script(in: origin.directory, running: ["claude", "--resume", id, message]))
    case .t3, .claude:
      self = .copy
    }
  }
}

extension [Todo] {
  public var resumeMessage: String {
    let titles = map(\.title).joined(separator: "; ")
    return count == 1
      ? "I finished this to-do and checked it off: \(titles). Check that it worked, then carry on."
      : "I finished these to-dos and checked them off: \(titles). Check that they worked, then carry on."
  }
}

private func script(in directory: String, running command: [String]) -> String {
  """
  #!/bin/sh
  rm -f -- "$0"
  cd -- \(directory.shellQuoted) || exit 1
  exec \(command.map(\.shellQuoted).joined(separator: " "))

  """
}

private func isOpenInClaude(_ id: String, home: URL) -> Bool {
  struct Entry: Decodable {
    let pid: pid_t
    let sessionId: String
  }
  let files = try? FileManager.default.contentsOfDirectory(
    at: home.appending(path: ".claude/sessions"), includingPropertiesForKeys: nil)
  return (files ?? []).contains { file in
    guard file.pathExtension == "json",
      let entry = try? JSONDecoder().decode(Entry.self, from: Data(contentsOf: file))
    else { return false }
    return entry.sessionId == id && kill(entry.pid, 0) == 0
  }
}

extension String {
  fileprivate var shellQuoted: String { "'" + replacing("'", with: "'\\''") + "'" }
}
