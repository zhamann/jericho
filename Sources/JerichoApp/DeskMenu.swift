import AppKit
import JerichoCore

@MainActor
final class DeskMenu: NSObject, NSMenuDelegate {
  private enum FollowUp {
    case untold, due, resuming, resumed, copied
  }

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
    [header] + connect + todos + [.separator(), addTodo] + done
      + [
        .separator(), settings,
        ActionItem("Quit", symbol: "power", key: "q") { NSApp.terminate(nil) },
      ]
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
    return .text(
      [
        ("Jericho", .systemFont(ofSize: 13, weight: .bold), .labelColor),
        (desk.problem ?? status, .menuFont(ofSize: 11), .secondaryLabelColor),
      ])
  }

  private var connect: [NSMenuItem] {
    guard !desk.connection.isConnected else { return [] }
    guard desk.installation != nil else {
      let advice =
        "To connect your agents, move Jericho to your Applications folder and open it again."
      return [
        .separator(),
        .text([(advice, .menuFont(ofSize: 0), .labelColor)]),
      ]
    }
    return [
      .separator(),
      ActionItem("Connect Agents…", symbol: "link") { [self] in confirmConnection() },
    ]
  }

  private var todos: [NSMenuItem] {
    let open = desk.list.open
    let own = open.filter { $0.origin == nil }
    var projects: [String] = []
    for project in open.compactMap(\.origin?.project) where !projects.contains(project) {
      projects.append(project)
    }
    let groups =
      projects.map { project in
        let todos = open.filter { $0.origin?.project == project }
        return (URL(filePath: project).lastPathComponent, todos)
      } + (own.isEmpty ? [] : [("Yours", own)])
    return groups.flatMap { name, todos in
      let title = NSMenuItem.text(
        [(name, .systemFont(ofSize: 11, weight: .semibold), .secondaryLabelColor)])
      return [.separator(), title] + todos.map(openRow)
    }
  }

  private var done: [NSMenuItem] {
    let todos = desk.list.done(since: Calendar.current.startOfDay(for: Date()))
    guard !todos.isEmpty else { return [] }
    let title = NSMenuItem.text(
      [("Done Today", .systemFont(ofSize: 11, weight: .semibold), .secondaryLabelColor)])
    let rest = todos.dropFirst(Self.longestDoneList).map(doneRow)
    return [.separator(), title] + todos.prefix(Self.longestDoneList).map(doneRow)
      + (rest.isEmpty ? [] : [.submenu("\(rest.count) More", symbol: "ellipsis", submenu(rest))])
  }

  private func openRow(_ todo: Todo) -> NSMenuItem {
    let steps = steps(for: todo)
    let submenu = steps.isEmpty ? nil : submenu(steps)
    let content = MenuRow.Content(
      symbol: "circle", title: todo.title,
      font: .systemFont(ofSize: 13, weight: .semibold), subtitle: todo.place)
    let row = checkbox(todo, content, opensSubmenu: submenu != nil)
    return .row(row, id: "open \(todo.id)", submenu: submenu)
  }

  private func doneRow(_ todo: Todo) -> NSMenuItem {
    let followUp = followUps[todo.id]
    let agent = todo.origin?.session?.agent.name ?? "The agent"
    let status: String? =
      switch followUp {
      case nil, .due: nil
      case .untold: "\(agent) hasn't been told"
      case .resuming: "Resuming \(agent)…"
      case .resumed: "\(agent) resumed"
      case .copied: "Message copied to paste in its chat"
      }
    let content = MenuRow.Content(
      symbol: "checkmark.circle.fill", title: todo.title,
      subtitle: status, isStruck: true)
    let button = MenuRow.Button(
      title: desk.resumption(after: [todo]) == .copy ? "Copy Message" : "Resume"
    ) { [self] in resume([todo]) }
    let row = checkbox(todo, content, button: followUp == .untold ? button : nil)
    return .row(row, id: "done \(todo.id) \(status ?? "")")
  }

  private func checkbox(
    _ todo: Todo, _ content: MenuRow.Content, opensSubmenu: Bool = false,
    button: MenuRow.Button? = nil
  ) -> MenuRow {
    let wasDone = content.isStruck
    weak var row: MenuRow?
    let made = MenuRow(content, opensSubmenu: opensSubmenu, button: button) { [self] in
      let isDone = row?.content.isStruck != true
      reportingProblems {
        try isDone ? finish(todo) : reopen(todo)
        row?.content.isStruck = isDone
        row?.content.symbol = isDone ? "checkmark.circle.fill" : "circle"
        row?.content.subtitle = isDone == wasDone ? content.subtitle : todo.place
        refreshOnceSettled()
      }
    }
    row = made
    return made
  }

  private func finish(_ todo: Todo) throws {
    try desk.commit(.complete(id: todo.id, at: Date()))
    followUps[todo.id] = todo.origin == nil ? nil : .due
  }

  private func reopen(_ todo: Todo) throws {
    try desk.commit(.reopen(id: todo.id))
    followUps[todo.id] = nil
  }

  private func steps(for todo: Todo) -> [NSMenuItem] {
    let details = todo.details.map { NSMenuItem.text([.details($0)]) }
    let open = todo.link.map { link in
      ActionItem(
        "Open \(link.host() ?? "System Settings")",
        symbol: link.host() == nil ? "gearshape" : "safari"
      ) { NSWorkspace.shared.open(link) }
    }
    open?.toolTip = todo.link?.absoluteString
    let tools = [open].compactMap(\.self) + todo.values.map(copyable)
    guard let details else { return tools }
    return [details] + (tools.isEmpty ? [] : [.separator()] + tools)
  }

  private func copyable(_ value: String) -> NSMenuItem {
    let content = MenuRow.Content(
      symbol: "doc.on.doc", title: value,
      font: .monospacedSystemFont(ofSize: 11, weight: .regular), note: "Copy")
    weak var row: MenuRow?
    let made = MenuRow(content) { [self] in
      copyText(value)
      row?.content.symbol = "checkmark"
      row?.content.note = "Copied"
    }
    made.toolTip = value
    row = made
    return .row(made)
  }

  private var addTodo: NSMenuItem {
    ActionItem("Add To-Do…", symbol: "plus") { [self] in
      let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
      field.placeholderString = "What do you need to do?"
      let alert = NSAlert()
      alert.messageText = "New To-Do"
      alert.accessoryView = field
      alert.addButton(withTitle: "Add")
      alert.addButton(withTitle: "Cancel")
      alert.window.initialFirstResponder = field
      guard ask(alert) == .alertFirstButtonReturn else { return }
      reportingProblems { try desk.commit(.add(Todo(title: field.stringValue))) }
    }
  }

  private var settings: NSMenuItem {
    let opensAtLogin = desk.opensAtLogin
    let login = ActionItem("Open at Login", isOn: opensAtLogin) { [self] in
      reportingProblems { try desk.setOpensAtLogin(!opensAtLogin) }
    }
    let disconnect = ActionItem("Disconnect Agents") { [self] in
      reportingProblems { try desk.connection.disconnect() }
    }
    return .submenu(
      "Settings", symbol: "gearshape",
      submenu(desk.connection.isConnected ? [login, disconnect] : [login]))
  }

  private func confirmConnection() {
    let alert = NSAlert()
    alert.messageText = "Connect your agents?"
    alert.informativeText =
      "Jericho adds a short skill to ~/.claude/skills and ~/.agents/skills that tells agents when to add a to-do, and puts the jericho command in ~/.local/bin. Agents pick it up in their next session."
    alert.addButton(withTitle: "Connect")
    alert.addButton(withTitle: "Cancel")
    alert.showsSuppressionButton = true
    alert.suppressionButton?.title = "Open Jericho at login"
    alert.suppressionButton?.state = .on
    guard ask(alert) == .alertFirstButtonReturn else { return }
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
        return reportUnreachable(todos)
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

  private func reportUnreachable(_ todos: [Todo]) {
    let alert = NSAlert()
    alert.messageText =
      "\(todos.first?.origin?.session?.agent.name ?? "The agent") couldn't be reached"
    alert.informativeText = "The message is copied. Paste it in the agent's chat so it carries on."
    show(alert)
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
      MainActor.assumeIsolated { _ = self.ask(alert) }
    }
  }

  private func ask(_ alert: NSAlert) -> NSApplication.ModalResponse {
    NSApp.activate()
    return alert.runModal()
  }
}
