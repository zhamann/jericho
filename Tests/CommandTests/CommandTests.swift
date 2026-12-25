import Foundation
import JerichoCore
import Testing

@Suite struct CommandTests {
  private let home = FileManager.default.temporaryDirectory
    .appending(path: "jericho-command-\(UUID().uuidString)")

  private func run(
    _ arguments: String..., in project: String, session: String = "codex-1"
  ) throws -> (status: Int32, output: String) {
    let folder = home.appending(path: project)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let process = Process()
    let output = Pipe()
    process.executableURL =
      URL(filePath: #filePath)
      .appending(path: "../../../.build/debug/jericho").standardizedFileURL
    process.arguments = arguments
    process.currentDirectoryURL = folder
    process.environment = ["JERICHO_HOME": home.path, "CODEX_THREAD_ID": session]
    process.standardOutput = output
    process.standardError = output
    try process.run()
    let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    return (process.terminationStatus, text)
  }

  @Test func handsOverATodoAndChecksItOff() throws {
    defer { try? FileManager.default.removeItem(at: home) }
    let store = Store(folders: Folders(environment: ["JERICHO_HOME": home.path]))
    let added = try run(
      "add", "Allow tag:ci to reach port 22", "--where", "Tailscale", "--link",
      "https://login.tailscale.com/admin/acls", "--copy", "tag:ci", "--copy", "22", in: "widgets")
    #expect(added.status == 0)
    let todo = try #require(try store.commit(at: Date()).open.first)
    #expect(todo.values == ["tag:ci", "22"])
    #expect(todo.origin?.session == Session(agent: .codex, id: "codex-1"))
    #expect(todo.origin?.projectName == "widgets")

    #expect(
      try run("list", in: "widgets").output == """
        \(todo.id)  Allow tag:ci to reach port 22
          Project: widgets
          Where: Tailscale
          Link: https://login.tailscale.com/admin/acls
          Copy: tag:ci
          Copy: 22

        """)
    #expect(try run("done", todo.id, in: "widgets").output == "Done: \(todo.title)\n")
    #expect(try store.commit(at: Date()).open.isEmpty)
  }

  @Test func showsOtherProjectsAndThePersonsOwnTodosOnlyWhenAskedForAll() throws {
    defer { try? FileManager.default.removeItem(at: home) }
    let store = Store(folders: Folders(environment: ["JERICHO_HOME": home.path]))
    #expect(try run("list", "--all", in: "widgets").output == "No open to-dos.\n")
    let own = try Todo(title: "Book the dentist", createdAt: Date())
    _ = try store.commit([.add(own)], at: Date())
    _ = try run("add", "Rotate the staging key", "--details", "One\nTwo", in: "gadgets")
    #expect(try run("list", in: "widgets").output == "No open to-dos for this project.\n")
    let other = try #require(try store.current().open.last)
    #expect(
      try run("list", "--all", in: "widgets").output == """
        \(own.id)  Book the dentist

        \(other.id)  Rotate the staging key
          Project: gadgets
          Details: One
          Two

        """)
  }

  @Test func checksOffATodoFromAnotherChatAndSaysItsAgentIsStillWaiting() throws {
    defer { try? FileManager.default.removeItem(at: home) }
    let store = Store(folders: Folders(environment: ["JERICHO_HOME": home.path]))
    _ = try run("add", "Rotate the staging key", in: "gadgets")
    let todo = try #require(try store.commit(at: Date()).open.first)
    #expect(try run("done", "nope", in: "widgets").status != 0)
    #expect(
      try run("done", todo.id, in: "widgets", session: "codex-2").output == """
        Done: Rotate the staging key
        The Codex chat that needed this hasn't been told.

        """)
    #expect(try store.commit(at: Date()).open.isEmpty)
  }

  @Test func refusesASecretInAnyField() throws {
    defer { try? FileManager.default.removeItem(at: home) }
    let secret = "gh" + "p_" + String(repeating: "a1", count: 18)
    for field in ["--where", "--details", "--copy"] {
      let result = try run("add", "Paste the token", field, secret, in: "widgets")
      #expect(result.status != 0)
      #expect(!result.output.contains(secret))
    }
    #expect(try run("list", in: "widgets").output == "No open to-dos for this project.\n")
  }
}
