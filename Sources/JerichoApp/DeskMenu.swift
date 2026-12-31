import AppKit
import JerichoCore

@MainActor
final class DeskMenu: NSObject, NSMenuDelegate {
  private static let longestDoneList = 5

  let menu = NSMenu()
  private let desk: Desk
  private let pasteboard: NSPasteboard
  private var followUps: [Todo.ID: FollowUp] = [:]
  private var settling: Task<Void, Never>?

  init(desk: Desk, pasteboard: NSPasteboard = .general) {
    self.desk = desk
    self.pasteboard = pasteboard
    super.init()
    menu.delegate = self
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    guard menu === self.menu else { return }
    menu.items = items
  }

  func refresh() {
    settling?.cancel()
    menu.change(to: items)
  }

  private func refreshOnceSettled() {
    settling?.cancel()
    settling = Task {
      try? await Task.sleep(for: .milliseconds(500))
      if !Task.isCancelled { settle() }
    }
  }

  func settle() {
    let due = desk.list.todos.filter { followUps[$0.id] == .due }
    let perAgent = Dictionary(grouping: due) {
      $0.origin?.session?.id.rawValue ?? $0.origin?.project
    }
    for todos in perAgent.values { resume(todos) }
    refresh()
  }

  private var items: [NSMenuItem] {
    let quit = ActionItem("Quit", symbol: "power") { NSApp.terminate(nil) }
    quit.keyEquivalent = "q"
    return [header] + connect + todos + [.separator(), addTodo] + done
      + [.separator(), settings, quit]
  }

  func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
    for other in menu.items { (other.view as? MenuRow)?.isHighlighted = other === item }
  }

  private func submenu(_ items: [NSMenuItem]) -> NSMenu {
    let menu = NSMenu()
    menu.delegate = self
    menu.items = items
    return menu
  }

  private var header: NSMenuItem {
    let count = desk.list.open.count
    let status =
      switch count {
      case 0: "Nothing needs you"
      case 1: "1 thing needs you"
      default: "\(count) things need you"
      }
    return .text([
      .line("Jericho", .systemFont(ofSize: 13, weight: .bold)),
      .line(desk.problem ?? status, .menuFont(ofSize: 11), .secondaryLabelColor),
    ])
  }

  private var connect: [NSMenuItem] {
    guard !desk.connection.isConnected else { return [] }
    guard desk.installation != nil else {
      let advice =
        "To connect your agents, move Jericho to your Applications folder and open it again."
      return [.separator(), .text([.line(advice, .menuFont(ofSize: 0))])]
    }
    return [
      .separator(),
      ActionItem("Connect Agents…", symbol: "link") { [self] in confirmConnection() },
    ]
  }

  private var todos: [NSMenuItem] {
    desk.list.openByProject.flatMap { todos in
      [.separator(), .heading(todos.first?.origin?.projectName ?? "Yours")] + todos.map(openRow)
    }
  }

  private var done: [NSMenuItem] {
    let rows = desk.list.done(since: Calendar.current.startOfDay(for: Date())).map(doneRow)
    guard !rows.isEmpty else { return [] }
    let rest = Array(rows.dropFirst(Self.longestDoneList))
    return [.separator(), .heading("Done Today")] + rows.prefix(Self.longestDoneList)
      + (rest.isEmpty ? [] : [.submenu("\(rest.count) More", symbol: "ellipsis", submenu(rest))])
  }

  private func openRow(_ todo: Todo) -> NSMenuItem {
    let content = MenuRow.Content(
      mark: .open, title: todo.title, font: .systemFont(ofSize: 13, weight: .semibold),
      subtitle: todo.place)
    return checkbox(todo, content, id: "open \(todo.id)", submenu: steps(for: todo))
  }

  private func doneRow(_ todo: Todo) -> NSMenuItem {
    let followUp = followUps[todo.id]
    let status = followUp?.status(of: [todo].agentName)
    let content = MenuRow.Content(mark: .done, title: todo.title, subtitle: status)
    return checkbox(
      todo, content, id: "done \(todo.id) \(status ?? "")",
      submenu: followUp == .untold ? [resume(todo)] : [])
  }

  private func resume(_ todo: Todo) -> NSMenuItem {
    let copies = desk.resumption(after: [todo]) == .copy
    return ActionItem(
      copies ? "Copy Message" : "Resume", symbol: copies ? "doc.on.doc" : "arrow.clockwise"
    ) { [self] in resume([todo]) }
  }

  private func checkbox(
    _ todo: Todo, _ content: MenuRow.Content, id: String, submenu items: [NSMenuItem]
  ) -> NSMenuItem {
    var content = content
    content.accessory = items.isEmpty ? .none : .chevron
    let row = MenuRow(content) { [self, content] row in
      reportingProblems {
        if row.content.mark == .done {
          try desk.commit(.reopen(id: todo.id))
          followUps[todo.id] = nil
          row.content.mark = .open
        } else {
          try desk.commit(.complete(id: todo.id, at: Date()))
          followUps[todo.id] = todo.origin == nil ? nil : .due
          row.content.mark = .done
        }
        row.content.subtitle = row.content.mark == content.mark ? content.subtitle : todo.place
        refreshOnceSettled()
      }
    }
    return .row(row, id: id, submenu: items.isEmpty ? nil : submenu(items))
  }

  private func steps(for todo: Todo) -> [NSMenuItem] {
    let details = todo.details.map { [NSMenuItem.text([.details($0)])] } ?? []
    let tools = (todo.link.map { [.open($0)] } ?? []) + todo.values.map(copyable)
    return Array([details, tools].filter { !$0.isEmpty }.joined(separator: [.separator()]))
  }

  private func copyable(_ value: String) -> NSMenuItem {
    let row = MenuRow(
      MenuRow.Content(
        mark: .value, title: value, font: .monospacedSystemFont(ofSize: 11, weight: .regular),
        accessory: .note("Copy"))
    ) { [self] row in
      copyText(value)
      row.content.mark = .copied
      row.content.accessory = .note("Copied")
    }
    row.toolTip = value
    return .row(row)
  }

  private var addTodo: NSMenuItem {
    ActionItem("Add To-Do…", symbol: "plus") { [self] in
      let title = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
      guard NSAlert.newTodo(title: title).ask() else { return }
      reportingProblems { try desk.commit(.add(Todo(title: title.stringValue))) }
    }
  }

  private var settings: NSMenuItem {
    let opensAtLogin = desk.opensAtLogin
    let login = ActionItem("Open at Login") { [self] in
      reportingProblems { try desk.setOpensAtLogin(!opensAtLogin) }
    }
    login.state = opensAtLogin ? .on : .off
    let disconnect = ActionItem("Disconnect Agents") { [self] in
      reportingProblems { try desk.connection.disconnect() }
    }
    return .submenu(
      "Settings", symbol: "gearshape",
      submenu(desk.connection.isConnected ? [login, disconnect] : [login]))
  }
}

extension DeskMenu {
  private func confirmConnection() {
    let alert = NSAlert.connection()
    guard alert.ask() else { return }
    reportingProblems {
      try desk.connect()
      if alert.suppressionButton?.state == .on { try desk.setOpensAtLogin(true) }
    }
  }

  private func resume(_ todos: [Todo]) {
    let resumption = desk.resumption(after: todos)
    guard resumption != .copy else { return copyMessage(for: todos) }
    if case .terminal = resumption { menu.cancelTracking() }
    follow(todos, .resuming)
    Task {
      guard await desk.resume(resumption) else {
        copyMessage(for: todos)
        return show(.unreachable(todos.agentName))
      }
      follow(todos, .resumed)
    }
  }

  private func copyMessage(for todos: [Todo]) {
    copyText(todos.resumeMessage)
    follow(todos, .copied)
  }

  private func follow(_ todos: [Todo], _ followUp: FollowUp) {
    for todo in todos { followUps[todo.id] = followUp }
    refresh()
  }

  private func copyText(_ text: String) {
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
    for (id, followUp) in followUps where followUp == .copied { followUps[id] = .untold }
    refresh()
  }

  private func reportingProblems(_ work: () throws -> Void) {
    do { try work() } catch { show(NSAlert(error: error)) }
  }

  private func show(_ alert: NSAlert) {
    menu.cancelTracking()
    RunLoop.main.perform(inModes: [.default]) {
      MainActor.assumeIsolated { _ = alert.ask() }
    }
  }
}
