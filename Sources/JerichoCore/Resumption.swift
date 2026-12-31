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
    let message = todos.resumeMessage
    switch session.agent {
    case .t3:
      let command = home.appending(path: ".t3/bin/t3")
      self =
        FileManager.default.isExecutableFile(atPath: command.path)
        ? .run(executable: command, arguments: ["thread", "send", session.id.rawValue, message])
        : .copy
    case .claude:
      self =
        openClaudeSessions(home: home).contains(session.id.rawValue)
        ? .copy
        : .terminal(
          script: script(
            in: origin.directory, running: ["claude", "--resume", session.id.rawValue, message])
        )
    case .codex:
      self = .terminal(
        script: script(
          in: origin.directory, running: ["codex", "resume", session.id.rawValue, message]))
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

private func openClaudeSessions(home: URL) -> Set<String> {
  struct Entry: Decodable {
    let pid: pid_t
    let sessionId: String
  }
  let files = try? FileManager.default.contentsOfDirectory(
    at: home.appending(path: ".claude/sessions"), includingPropertiesForKeys: nil)
  let entries = (files ?? []).filter { $0.pathExtension == "json" }.compactMap {
    try? JSONDecoder().decode(Entry.self, from: Data(contentsOf: $0))
  }
  return Set(entries.filter { kill($0.pid, 0) == 0 }.map(\.sessionId))
}

extension String {
  fileprivate var shellQuoted: String { "'" + replacing("'", with: "'\\''") + "'" }
}
