import Foundation
import Testing

@testable import JerichoCore

@Suite struct StoreTests {
  @Test func showsWaitingChangesBeforeTheAppTakesThem() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    let todo = try Todo(title: "Allow port 22")
    try store.submit(.add(todo), at: noon)
    #expect(try store.current().open == [todo])
    #expect(try store.commit(at: noon).open == [todo])
    #expect(try store.commit(at: noon).open == [todo])
  }

  @Test func appliesChangesFromBothInboxesInOrder() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    let todo = try Todo(title: "Allow port 22")
    let blocked = home.folders.inboxes[0]
    try home.write("", to: "Library/Application Support/Jericho/Inbox")
    try store.submit(.add(todo), at: noon)
    try FileManager.default.removeItem(at: blocked)
    try store.submit(.complete(id: todo.id, at: noon), at: noon.addingTimeInterval(1))
    #expect(try store.commit(at: noon).open.isEmpty)
    #expect(try store.current().todos.map(\.id) == [todo.id])
  }

  @Test func forgetsDoneTodosAfterThirtyDays() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    let done = try Todo(title: "Done", doneAt: noon)
    let open = try Todo(title: "Open")
    _ = try store.commit([.add(done), .add(open)], at: noon)
    let day: TimeInterval = 24 * 60 * 60
    #expect(try store.commit(at: noon.addingTimeInterval(29 * day)).todos == [done, open])
    #expect(try store.commit(at: noon.addingTimeInterval(31 * day)).todos == [open])
  }

  @Test func opensAListSavedByAnEarlierVersion() throws {
    let home = try TemporaryHome()
    try home.write(
      """
      {"todos": [{
        "id": "abc234", "title": "Allow port 22", "place": "Tailscale", "values": ["tag:ci"],
        "link": "https://example.com/rules", "createdAt": "2026-12-01T10:00:00Z",
        "origin": {
          "project": "/projects/widgets", "directory": "/projects/widgets/api",
          "session": {"agent": "codex", "id": "session-1"}
        }
      }]}
      """, to: "Library/Application Support/Jericho/todos.json")
    let todo = try #require(try Store(folders: home.folders).commit(at: noon).open.first)
    #expect(todo.id == "abc234")
    #expect(todo.link?.absoluteString == "https://example.com/rules")
    #expect(todo.origin?.directory == "/projects/widgets/api")
    #expect(todo.origin?.session == Session(agent: .codex, id: "session-1"))
  }

  @Test func keepsAListItCannotRead() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    let list = "Library/Application Support/Jericho/todos.json"
    try home.write("not a list", to: list)
    #expect(throws: (any Error).self) {
      try store.commit([.add(Todo(title: "New"))], at: noon)
    }
    #expect(try String(contentsOf: home.url.appending(path: list), encoding: .utf8) == "not a list")
  }

  @Test func skipsWaitingFilesThatAreNotChanges() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    try home.write("{}", to: "temporary/Jericho/1.json")
    let todo = try Todo(title: "Allow port 22")
    try store.submit(.add(todo), at: noon)
    #expect(try store.commit(at: noon).open == [todo])
  }
}
