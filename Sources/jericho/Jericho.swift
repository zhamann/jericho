import ArgumentParser
import Foundation
import JerichoCore

@main
struct Jericho: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "jericho",
    abstract: "Hand a person the steps only they can do.",
    subcommands: [Add.self, List.self, Done.self])
}

private struct Context {
  let store: Store
  let origin: Origin
  let now = Date()

  init() {
    let process = ProcessInfo.processInfo
    store = Store(folders: Folders(environment: process.environment))
    origin = Origin(
      directory: URL(filePath: FileManager.default.currentDirectoryPath),
      session: Session(environment: process.environment))
  }
}

struct Add: ParsableCommand {
  static let configuration = CommandConfiguration(abstract: "Add a to-do to the person's list.")

  @Argument(help: "The action, in a few words.")
  var title: String

  @Option(name: .customLong("where"), help: "The site or app where it's done.")
  var place: String?

  @Option(help: "The page where it's done.")
  var link: String?

  @Option(help: "The steps to follow. Takes Markdown.")
  var details: String?

  @Option(help: "An exact value to paste. Repeat it for more than one.")
  var copy: [String] = []

  func run() throws {
    guard
      !([title, place, link, details].compactMap(\.self) + copy).contains(where: containsSecret)
    else {
      throw ValidationError(
        "This looks like it contains a password, key or token. Say where to find it instead.")
    }
    let context = Context()
    let todo = try Todo(
      title: title, place: place, link: link, details: details, values: copy,
      origin: context.origin, createdAt: context.now)
    try context.store.submit(.add(todo), at: context.now)
    print("Added \(todo.id)")
  }
}

struct List: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "Show the open to-dos agents added for this project.")

  @Flag(help: "Show every open to-do, including other projects' and the person's own.")
  var all = false

  func run() throws {
    let context = Context()
    let list = try context.store.current()
    let todos = all ? list.open : list.open(inProject: context.origin.project)
    guard !todos.isEmpty else {
      print(all ? "No open to-dos." : "No open to-dos for this project.")
      return
    }
    print(todos.map(\.summary).joined(separator: "\n\n"))
  }
}

struct Done: ParsableCommand {
  static let configuration = CommandConfiguration(abstract: "Check off a to-do.")

  @Argument(help: "The ID that list shows.")
  var id: String

  func run() throws {
    let context = Context()
    guard let todo = try context.store.current().open.first(where: { $0.id == id }) else {
      throw ValidationError("There's no open to-do \(id).")
    }
    try context.store.submit(.complete(id: id, at: context.now), at: context.now)
    print("Done: \(todo.title)")
    if let session = todo.origin?.session, session != context.origin.session {
      print("The \(session.agent.name) chat that needed this hasn't been told.")
    }
  }
}

extension Todo {
  fileprivate var summary: String {
    let fields: [(String, String?)] =
      [
        ("Project", origin?.projectName), ("Where", place), ("Link", link?.absoluteString),
        ("Details", details),
      ] + values.map { ("Copy", $0) }
    let lines = fields.compactMap { label, value in value.map { "\(label): \($0)" } }
    return (["\(id)  \(title)"] + lines).joined(separator: "\n")
      .replacing("\n", with: "\n  ")
  }
}
