import AppKit

extension NSAlert {
  static func newTodo(title: NSTextField) -> NSAlert {
    title.placeholderString = "What do you need to do?"
    let alert = NSAlert("New To-Do", buttons: "Add", "Cancel")
    alert.accessoryView = title
    alert.window.initialFirstResponder = title
    return alert
  }

  static func connection() -> NSAlert {
    let alert = NSAlert(
      "Connect your agents?",
      "Jericho adds a short skill to ~/.claude/skills and ~/.agents/skills that tells agents when to add a to-do, and puts the jericho command in ~/.local/bin. Agents pick it up in their next session.",
      buttons: "Connect", "Cancel")
    alert.showsSuppressionButton = true
    alert.suppressionButton?.title = "Open Jericho at login"
    alert.suppressionButton?.state = .on
    return alert
  }

  static func unreachable(_ agent: String) -> NSAlert {
    NSAlert(
      "\(agent) couldn't be reached",
      "The message is copied. Paste it in the agent's chat so it carries on.")
  }

  func ask() -> Bool {
    NSApp.activate()
    return runModal() == .alertFirstButtonReturn
  }

  private convenience init(_ message: String, _ explanation: String = "", buttons: String...) {
    self.init()
    messageText = message
    informativeText = explanation
    for title in buttons { addButton(withTitle: title) }
  }
}
