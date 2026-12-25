import Foundation
import Testing

@testable import JerichoCore

@Suite struct SessionTests {
  @Test func prefersTheAppThatOwnsTheConversation() {
    let claude = ["CLAUDE_CODE_SESSION_ID": "claude-1"]
    let codex = claude.merging(["CODEX_THREAD_ID": "codex-1"]) { $1 }
    let t3 = codex.merging(["T3CODE_THREAD_ID": "t3-1"]) { $1 }
    #expect(Session(environment: [:]) == nil)
    #expect(Session(environment: claude) == Session(agent: .claude, id: "claude-1"))
    #expect(Session(environment: codex) == Session(agent: .codex, id: "codex-1"))
    #expect(Session(environment: t3) == Session(agent: .t3, id: "t3-1"))
  }

  @Test(arguments: ["--dangerously-skip-permissions", "a b", "a;b", ""])
  func rejectsIDsThatCouldActAsOptions(id: String) {
    #expect(Session(agent: .claude, id: id) == nil)
    let json = #"{"agent":"claude","id":"\#(id)"}"#
    #expect(throws: DecodingError.self) {
      try JSONDecoder().decode(Session.self, from: Data(json.utf8))
    }
  }

  @Test func treatsAWorktreeAsItsProject() throws {
    let home = try TemporaryHome()
    try home.write("ref: main", to: "widgets/.git/HEAD")
    try home.write("", to: "widgets/src/app.js")
    try home.write(
      "gitdir: \(home.url.path)/widgets/.git/worktrees/fix\n", to: "worktrees/fix/.git")
    try home.write("", to: "loose/notes.txt")
    let project = home.url.appending(path: "widgets").path
    #expect(projectFolder(containing: home.url.appending(path: "widgets/src")).path == project)
    #expect(projectFolder(containing: home.url.appending(path: "worktrees/fix")).path == project)
    let loose = home.url.appending(path: "loose")
    #expect(projectFolder(containing: loose).path == loose.path)
  }

  @Test func acceptsT3ThreadsStartedFromItsCommandLine() {
    let environment = ["T3CODE_THREAD_ID": "mcp:0199-made-up", "CLAUDE_CODE_SESSION_ID": "other"]
    #expect(
      Session(environment: environment) == Session(agent: .t3, id: "mcp:0199-made-up"))
  }
}
