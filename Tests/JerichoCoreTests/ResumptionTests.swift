import Foundation
import Testing

@testable import JerichoCore

@Suite struct ResumptionTests {
  private func todo(_ title: String, in directory: URL, _ agent: Agent?) throws -> Todo {
    try Todo(
      title: title,
      origin: Origin(
        directory: directory, session: agent.flatMap { Session(agent: $0, id: "session-1") }),
      createdAt: noon)
  }

  @Test(arguments: [(Agent.claude, ["--resume", "session-1"]), (.codex, ["resume", "session-1"])])
  func passesTheMessageToTheTerminalExactly(agent: Agent, options: [String]) throws {
    let home = try TemporaryHome()
    let project = home.url.appending(path: "it's a project")
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    let recorder = "#!/bin/sh\npwd -P\nprintf '%s\\n' \"$@\"\n"
    try home.write(recorder, to: "bin/\(agent.rawValue)", executable: true)

    let todo = try todo("Set it to $(id) & 'done' `now`", in: project, agent)
    guard case .terminal(let script) = Resumption(after: [todo], home: home.url) else {
      Issue.record("Expected a terminal script")
      return
    }
    try home.write(script, to: "resume.command", executable: true)

    let process = Process()
    let output = Pipe()
    process.executableURL = home.url.appending(path: "resume.command")
    process.environment = ["PATH": "\(home.url.path)/bin:/usr/bin:/bin"]
    process.standardOutput = output
    try process.run()
    let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    let folder = try #require(realpath(project.path, nil).map { String(cString: $0) })
    #expect(
      text.split(separator: "\n").map(String.init) == [folder] + options + [[todo].resumeMessage])
    #expect(
      !FileManager.default.fileExists(atPath: home.url.appending(path: "resume.command").path))
  }

  @Test func copiesTheMessageWhenClaudeStillHasTheSessionOpen() throws {
    let home = try TemporaryHome()
    let todo = try todo("Allow port 22", in: home.url, .claude)
    let entry = { (pid: pid_t) in #"{"pid":\#(pid),"sessionId":"session-1"}"# }
    try home.write(entry(getpid()), to: ".claude/sessions/1.json")
    #expect(Resumption(after: [todo], home: home.url) == .copy)
    try home.write(entry(pid_t.max), to: ".claude/sessions/1.json")
    #expect(Resumption(after: [todo], home: home.url) != .copy)
  }

  @Test func sendsToT3WhenItIsInstalled() throws {
    let home = try TemporaryHome()
    let todo = try todo("Allow port 22", in: home.url, .t3)
    #expect(Resumption(after: [todo], home: home.url) == .copy)
    try home.write("#!/bin/sh\n", to: ".t3/bin/t3", executable: true)
    #expect(
      Resumption(after: [todo], home: home.url)
        == .run(
          executable: home.url.appending(path: ".t3/bin/t3"),
          arguments: ["thread", "send", "session-1", [todo].resumeMessage]))
  }

  @Test func copiesTheMessageForAgentsItCannotReopen() throws {
    let home = try TemporaryHome()
    #expect(
      try Resumption(after: [todo("Allow port 22", in: home.url, nil)], home: home.url) == .copy)
  }
}
