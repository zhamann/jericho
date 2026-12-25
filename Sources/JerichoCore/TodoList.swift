import Foundation

public enum Change: Codable, Equatable, Sendable {
  case add(Todo)
  case complete(id: Todo.ID, at: Date)
  case reopen(id: Todo.ID)
}

public struct TodoList: Codable, Equatable, Sendable {
  public private(set) var todos: [Todo] = []

  public init() {}

  public var open: [Todo] { todos.filter { $0.doneAt == nil } }

  public func open(inProject project: String) -> [Todo] {
    open.filter { $0.origin?.project == project }
  }

  public func done(since date: Date) -> [Todo] {
    todos.filter { ($0.doneAt ?? .distantPast) >= date }
      .sorted { $0.doneAt! > $1.doneAt! }
  }

  public mutating func apply(_ change: Change) {
    switch change {
    case .add(let todo):
      guard !todos.contains(where: { $0.id == todo.id }) else { return }
      todos.append(todo)
    case .complete(let id, let date):
      update(id) { $0.doneAt = $0.doneAt ?? date }
    case .reopen(let id):
      update(id) { $0.doneAt = nil }
    }
  }

  public mutating func forgetDone(before date: Date) {
    todos.removeAll { ($0.doneAt ?? .distantFuture) < date }
  }

  private mutating func update(_ id: Todo.ID, _ edit: (inout Todo) -> Void) {
    guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
    edit(&todos[index])
  }
}
