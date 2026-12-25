import AppKit
import JerichoCore
import Testing

@testable import JerichoUI

@MainActor
@Suite struct DeskMenuTests {
  @Test func movesAToDoToDoneTodayAndBack() throws {
    let desk = try TemporaryDesk(Todo(title: "Book the dentist", createdAt: Date()))
    #expect(desk.rows() == ["○ Book the dentist"])
    try desk.click("Book the dentist")
    #expect(desk.rows() == ["✓ Book the dentist"])
    try desk.click("Book the dentist")
    #expect(desk.rows() == ["○ Book the dentist"])
  }

  @Test func checkingOffResumesTheAgent() async throws {
    let waiting = try todo(for: .t3)
    let desk = try TemporaryDesk(waiting)
    try desk.click("Allow port 22")
    #expect(desk.rows() == ["✓ Allow port 22, Resuming T3 Code…"])
    #expect(try await desk.messages() == [[waiting].resumeMessage])
    #expect(desk.rows() == ["✓ Allow port 22, T3 Code resumed"])
  }

  @Test func resumesAnAgentOnceForSeveralToDos() async throws {
    let first = try todo(for: .t3)
    let second = try Todo(title: "Set the description", origin: first.origin, createdAt: Date())
    let desk = try TemporaryDesk(first, second)
    click(try desk.row("Allow port 22"))
    try desk.click("Set the description")
    #expect(try await desk.messages() == [[first, second].resumeMessage])
  }

  @Test func clickingAgainRightAwayTellsNobody() throws {
    let desk = try TemporaryDesk(todo(for: .t3))
    click(try desk.row("Allow port 22"))
    try desk.click("Allow port 22")
    #expect(desk.rows() == ["○ Allow port 22"])
  }

  @Test func onlyTheLatestCopiedMessageCountsAsCopied() throws {
    let elsewhere = Origin(directory: URL(filePath: "/projects/storefront"), session: nil)
    let first = try todo(for: nil)
    let second = try Todo(title: "Set the description", origin: elsewhere, createdAt: Date())
    let desk = try TemporaryDesk(first, second)
    try desk.click("Allow port 22")
    #expect(desk.pasteboard.string(forType: .string) == [first].resumeMessage)
    try desk.click("Set the description")
    #expect(desk.pasteboard.string(forType: .string) == [second].resumeMessage)
    #expect(
      Set(desk.rows()) == [
        "✓ Set the description, Message copied to paste in its chat",
        "✓ Allow port 22, The agent hasn't been told",
      ])
    #expect(try desk.row("Allow port 22").button?.title == "Copy Message")
  }

  @Test func saysNothingAboutToDosTheAgentCheckedOff() throws {
    let desk = try TemporaryDesk(
      Todo(title: "Allow port 22", origin: widgets(), createdAt: Date(), doneAt: Date()))
    #expect(desk.rows() == ["✓ Allow port 22"])
  }

  @Test func copiesTheExactValue() throws {
    let value = #"{"src": ["tag:ci"]}"#
    let desk = try TemporaryDesk(
      Todo(title: "Allow port 22", values: [value], origin: widgets(), createdAt: Date()))
    let steps = try desk.submenu("Allow port 22")
    let row = try desk.row(value, in: steps)
    click(row)
    #expect(desk.pasteboard.string(forType: .string) == value)
    #expect(row.content.note == "Copied")
  }

  @Test func opensASubmenuOnlyWhenThereAreSteps() throws {
    let detailed = try Todo(title: "Allow port 22", details: "Add a rule.", createdAt: Date())
    #expect(try TemporaryDesk(detailed).submenu("Allow port 22")?.items.count == 1)
    #expect(try TemporaryDesk(todo(for: nil)).submenu("Allow port 22") == nil)
  }

  @Test func listsAgentsToDosBeforeTypedOnes() throws {
    let desk = try TemporaryDesk(
      Todo(title: "Book the dentist", createdAt: Date()), todo(for: nil))
    #expect(desk.rows() == ["○ Allow port 22", "○ Book the dentist"])
  }

  private func todo(for agent: Agent?) throws -> Todo {
    let session = agent.flatMap { Session(agent: $0, id: "0199-made-up") }
    return try Todo(title: "Allow port 22", origin: widgets(session), createdAt: Date())
  }

  private func widgets(_ session: Session? = nil) -> Origin {
    Origin(directory: URL(filePath: "/projects/widgets"), session: session)
  }
}

@MainActor
private func click(_ row: MenuRow) { _ = row.accessibilityPerformPress() }

@MainActor
private final class TemporaryDesk {
  let desk: Desk
  let pasteboard = NSPasteboard.withUniqueName()
  private let deskMenu: DeskMenu
  private let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  init(_ todos: Todo...) throws {
    _ = NSApplication.shared
    try installT3(in: home)
    let folders = Folders(home: home, temporary: home.appending(path: "tmp"))
    _ = try Store(folders: folders).commit(todos.map { .add($0) }, at: Date())
    desk = Desk(folders: folders, installation: nil)
    deskMenu = DeskMenu(desk: desk, pasteboard: pasteboard)
    deskMenu.refresh()
  }

  isolated deinit {
    pasteboard.releaseGlobally()
    try? FileManager.default.removeItem(at: home)
  }

  func messages() async throws -> [String] {
    while rows().contains(where: { $0.contains("Resuming") }) {
      try await Task.sleep(for: .milliseconds(10))
    }
    let sent = try String(contentsOf: home.appending(path: "sent"), encoding: .utf8)
    return sent.split(separator: "\n").map(String.init)
  }

  func rows() -> [String] {
    deskMenu.menu.items.compactMap { ($0.view as? MenuRow)?.content }.map { content in
      [(content.isStruck ? "✓ " : "○ ") + content.title, content.subtitle].compactMap(\.self)
        .joined(separator: ", ")
    }
  }

  func click(_ title: String) throws {
    JerichoUITests.click(try row(title))
    deskMenu.settle()
  }

  func row(_ title: String, in menu: NSMenu? = nil) throws -> MenuRow {
    try #require(
      (menu ?? deskMenu.menu).items.compactMap { $0.view as? MenuRow }
        .first { $0.content.title == title })
  }

  func submenu(_ title: String) throws -> NSMenu? {
    let row = try row(title)
    return deskMenu.menu.items.first { $0.view === row }?.submenu
  }
}

private func installT3(in home: URL) throws {
  let command = home.appending(path: ".t3/bin/t3")
  try FileManager.default.createDirectory(
    at: command.deletingLastPathComponent(), withIntermediateDirectories: true)
  try Data("#!/bin/sh\necho \"$4\" >> '\(home.path)/sent'\n".utf8).write(to: command)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: command.path)
}
