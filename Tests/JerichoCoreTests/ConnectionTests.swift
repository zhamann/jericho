import Foundation
import Testing

@testable import JerichoCore

@Suite struct ConnectionTests {
  private let command = URL(filePath: "/Applications/Jericho.app/Contents/Helpers/jericho")
  private let paths = [
    ".local/bin/jericho", ".claude/skills/jericho/SKILL.md", ".agents/skills/jericho/SKILL.md",
  ]

  @Test func removesOnlyWhatItAdded() throws {
    let home = try TemporaryHome()
    let connection = Connection(home: home.url)
    try home.write("mine", to: ".claude/skills/other/SKILL.md")
    try connection.connect(command: command, skill: Data("skill".utf8))
    #expect(connection.isConnected)
    try connection.connect(command: command, skill: Data("newer skill".utf8))
    let skill = home.url.appending(path: paths[1])
    #expect(try String(contentsOf: skill, encoding: .utf8) == "newer skill")
    try connection.disconnect()
    #expect(!connection.isConnected)
    for path in paths {
      #expect((try? home.url.appending(path: path).resourceValues(forKeys: [.nameKey])) == nil)
    }
    #expect(
      FileManager.default.fileExists(
        atPath: home.url.appending(path: ".claude/skills/other/SKILL.md").path))
  }

  @Test func leavesAnotherToolsCommandAlone() throws {
    let home = try TemporaryHome()
    try home.write("another tool", to: paths[0])
    let connection = Connection(home: home.url)
    let link = home.url.appending(path: paths[0])
    #expect(throws: Connection.Problem.commandTaken(link.path)) {
      try connection.connect(command: command, skill: Data())
    }
    try connection.disconnect()
    #expect(try String(contentsOf: link, encoding: .utf8) == "another tool")
  }
}
