import AppKit

final class ActionItem: NSMenuItem {
  private let run: @MainActor () -> Void

  init(
    _ title: String, symbol: String? = nil, run: @escaping @MainActor () -> Void
  ) {
    self.run = run
    super.init(title: title, action: #selector(choose), keyEquivalent: "")
    target = self
    if let symbol { show(symbol) }
  }

  @available(*, unavailable)
  required init(coder: NSCoder) { fatalError() }

  @MainActor @objc private func choose() { run() }
}

extension NSMenuItem {
  static func submenu(_ title: String, symbol: String, _ submenu: NSMenu) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    item.show(symbol)
    item.submenu = submenu
    return item
  }

  static func open(_ link: URL) -> NSMenuItem {
    let item = ActionItem(
      "Open \(link.host() ?? "System Settings")",
      symbol: link.host() == nil ? "gearshape" : "safari"
    ) { NSWorkspace.shared.open(link) }
    item.toolTip = link.absoluteString
    return item
  }

  @MainActor
  static func row(_ row: MenuRow, id: String = "", submenu: NSMenu? = nil) -> NSMenuItem {
    let item = ActionItem("") { _ = row.accessibilityPerformPress() }
    item.identifier = NSUserInterfaceItemIdentifier(id)
    item.view = row
    item.submenu = submenu
    return item
  }

  @MainActor
  static func heading(_ title: String) -> NSMenuItem {
    text([.line(title, .systemFont(ofSize: 11, weight: .semibold), .secondaryLabelColor)])
  }

  @MainActor
  static func text(_ lines: [NSAttributedString]) -> NSMenuItem {
    let labels = lines.map { line in
      let label = NSTextField(wrappingLabelWithString: "")
      label.attributedStringValue = line
      label.isSelectable = false
      label.preferredMaxLayoutWidth = MenuRow.width - 32
      return label
    }
    let stack = NSStackView(views: labels)
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 2
    stack.edgeInsets = NSEdgeInsets(top: 5, left: 16, bottom: 5, right: 16)
    stack.frame.size = NSSize(width: MenuRow.width, height: stack.fittingSize.height)
    let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    item.identifier = NSUserInterfaceItemIdentifier(lines.map(\.string).joined(separator: "\n"))
    item.view = stack
    return item
  }

  func show(_ symbol: String) {
    image = .menuSymbol(symbol)
    #if compiler(>=6.4)
      if #available(macOS 27, *) { preferredImageVisibility = .visible }
    #endif
  }
}

extension NSAttributedString {
  static func line(
    _ text: String, _ font: NSFont, _ color: NSColor = .labelColor
  ) -> NSAttributedString {
    NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
  }
}

extension NSMenu {
  func change(to items: [NSMenuItem]) {
    func key(_ item: NSMenuItem) -> String { item.identifier?.rawValue ?? item.title }
    for change in items.map(key).difference(from: self.items.map(key)) {
      switch change {
      case .remove(let offset, _, _): removeItem(at: offset)
      case .insert(let offset, _, _): insertItem(items[offset], at: offset)
      }
    }
  }
}

extension NSImage {
  static func menuSymbol(_ name: String) -> NSImage? {
    let style = SymbolConfiguration(pointSize: 13, weight: .regular)
    guard
      let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(style)
    else { return nil }
    let image = NSImage(size: NSSize(width: 18, height: 16), flipped: false) { bounds in
      let scale = min(1, bounds.width / symbol.size.width, bounds.height / symbol.size.height)
      let size = NSSize(width: symbol.size.width * scale, height: symbol.size.height * scale)
      symbol.draw(
        in: NSRect(
          x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2, width: size.width,
          height: size.height))
      return true
    }
    image.isTemplate = true
    return image
  }
}
