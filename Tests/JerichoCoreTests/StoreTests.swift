import Foundation
import Testing

@testable import JerichoCore

@Suite struct StoreTests {
  @Test func showsWaitingChangesBeforeTheAppTakesThem() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    let todo = try Todo(title: "Allow port 22", createdAt: noon)
    try store.submit(.add(todo), at: noon)
    #expect(try store.current().open == [todo])
    #expect(try store.commit(at: noon).open == [todo])
    #expect(try store.commit(at: noon).open == [todo])
  }

  @Test func appliesChangesFromBothInboxesInOrder() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    let todo = try Todo(title: "Allow port 22", createdAt: noon)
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
    let done = try Todo(title: "Done", createdAt: noon, doneAt: noon)
    let open = try Todo(title: "Open", createdAt: noon)
    _ = try store.commit([.add(done), .add(open)], at: noon)
    let day: TimeInterval = 24 * 60 * 60
    #expect(try store.commit(at: noon.addingTimeInterval(29 * day)).todos == [done, open])
    #expect(try store.commit(at: noon.addingTimeInterval(31 * day)).todos == [open])
  }

  @Test func keepsAListItCannotRead() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    let list = "Library/Application Support/Jericho/todos.json"
    try home.write("not a list", to: list)
    #expect(throws: (any Error).self) {
      try store.commit([.add(Todo(title: "New", createdAt: noon))], at: noon)
    }
    #expect(try String(contentsOf: home.url.appending(path: list), encoding: .utf8) == "not a list")
  }

  @Test func skipsWaitingFilesThatAreNotChanges() throws {
    let home = try TemporaryHome()
    let store = Store(folders: home.folders)
    try home.write("{}", to: "temporary/Jericho/1.json")
    let todo = try Todo(title: "Allow port 22", createdAt: noon)
    try store.submit(.add(todo), at: noon)
    #expect(try store.commit(at: noon).open == [todo])
  }
}
