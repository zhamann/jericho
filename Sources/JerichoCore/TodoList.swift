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

  public var openByProject: [[Todo]] {
    let projects = open.compactMap(\.origin?.project).reduce(into: [String?]()) { seen, project in
      if !seen.contains(project) { seen.append(project) }
    }
    return (projects + [nil])
      .map { project in open.filter { $0.origin?.project == project } }
      .filter { !$0.isEmpty }
  }

  public func done(since date: Date) -> [Todo] {
    todos.filter { ($0.doneAt ?? .distantPast) >= date }
      .sorted(using: KeyPathComparator(\.doneAt, order: .reverse))
  }

  mutating func apply(_ changes: [Change]) {
    for change in changes {
      switch change {
      case .add(let todo):
        if !todos.contains(where: { $0.id == todo.id }) { todos.append(todo) }
      case .complete(let id, let date):
        update(id) { $0.doneAt = $0.doneAt ?? date }
      case .reopen(let id):
        update(id) { $0.doneAt = nil }
      }
    }
  }

  mutating func forgetDone(before date: Date) {
    todos.removeAll { ($0.doneAt ?? .distantFuture) < date }
  }

  private mutating func update(_ id: Todo.ID, _ edit: (inout Todo) -> Void) {
    guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
    edit(&todos[index])
  }
}
