import AppKit

final class MenuRow: NSView {
  struct Content {
    var symbol: String
    var title: String
    var font = NSFont.menuFont(ofSize: 0)
    var subtitle: String?
    var note: String?
    var isStruck = false
  }

  struct Button {
    var title: String
    var click: @MainActor () -> Void
  }

  static let width: CGFloat = 350
  private static let textInset: CGFloat = 40

  var content: Content { didSet { render() } }
  var isHighlighted = false { didSet { render() } }
  let button: Button?

  private let opensSubmenu: Bool
  private let click: @MainActor () -> Void
  private let selection = NSVisualEffectView()
  private let icon = NSImageView()
  private let title = NSTextField(wrappingLabelWithString: "")
  private let subtitle = NSTextField(labelWithString: "")
  private let note = NSTextField(labelWithString: "")
  private let chevron = NSImageView()
  private let pushButton = NSButton()

  init(
    _ content: Content, opensSubmenu: Bool = false, button: Button? = nil,
    click: @escaping @MainActor () -> Void
  ) {
    self.content = content
    self.opensSubmenu = opensSubmenu
    self.button = button
    self.click = click
    super.init(frame: .zero)
    build()
    render()
    frame.size = NSSize(width: Self.width, height: fittingSize.height)
    autoresizingMask = .width
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override func mouseDown(with event: NSEvent) {}

  override func mouseUp(with event: NSEvent) {
    let point = convert(event.locationInWindow, from: nil)
    let takesClicksAnywhere = !opensSubmenu && button == nil
    guard bounds.contains(point), takesClicksAnywhere || point.x < Self.textInset else { return }
    click()
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard let hit = super.hitTest(point) else { return nil }
    return hit.isDescendant(of: pushButton) ? hit : self
  }

  override func accessibilityPerformPress() -> Bool {
    click()
    return true
  }

  @objc private func pressButton() { button?.click() }

  private func build() {
    selection.material = .selection
    selection.isEmphasized = true
    selection.state = .active
    selection.wantsLayer = true
    selection.layer?.cornerRadius = 7
    selection.layer?.cornerCurve = .continuous
    title.isSelectable = false
    title.maximumNumberOfLines = 4
    title.cell?.truncatesLastVisibleLine = true
    subtitle.font = .menuFont(ofSize: 11)
    let text = NSStackView(views: [title, subtitle])
    text.orientation = .vertical
    text.alignment = .leading
    text.spacing = 0
    for view in [selection, icon, text] { place(view) }
    NSLayoutConstraint.activate([
      selection.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 5),
      selection.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
      selection.topAnchor.constraint(equalTo: topAnchor),
      selection.bottomAnchor.constraint(equalTo: bottomAnchor),
      icon.centerXAnchor.constraint(equalTo: leadingAnchor, constant: 24),
      icon.centerYAnchor.constraint(equalTo: title.firstBaselineAnchor, constant: -4.5),
      text.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.textInset),
      text.topAnchor.constraint(equalTo: topAnchor, constant: 4),
      text.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
    ])
    title.preferredMaxLayoutWidth = Self.width - Self.textInset - buildAccessory()
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
  }

  private func buildAccessory() -> CGFloat {
    if opensSubmenu {
      chevron.image = NSImage(systemSymbolName: "chevron.right", accessibilityDescription: nil)
      chevron.symbolConfiguration = .init(pointSize: 11, weight: .bold)
      return place(chevron, width: 8, margin: 20)
    }
    if let button {
      pushButton.title = button.title
      pushButton.bezelStyle = .push
      pushButton.controlSize = .small
      pushButton.font = .systemFont(ofSize: 11, weight: .medium)
      pushButton.target = self
      pushButton.action = #selector(pressButton)
      return place(pushButton, width: pushButton.fittingSize.width, margin: 16)
    }
    guard content.note != nil else { return 16 }
    note.font = .menuFont(ofSize: 11)
    note.alignment = .right
    return place(note, width: 40, margin: 16)
  }

  private func place(_ accessory: NSView, width: CGFloat, margin: CGFloat) -> CGFloat {
    place(accessory)
    let vertical =
      accessory === note
      ? accessory.firstBaselineAnchor.constraint(equalTo: title.firstBaselineAnchor)
      : accessory.centerYAnchor.constraint(equalTo: centerYAnchor)
    NSLayoutConstraint.activate([
      accessory.widthAnchor.constraint(equalToConstant: width),
      accessory.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -margin),
      vertical,
    ])
    return 10 + width + margin
  }

  private func place(_ view: NSView) {
    view.translatesAutoresizingMaskIntoConstraints = false
    addSubview(view)
  }

  private func render() {
    func color(_ normal: NSColor) -> NSColor {
      isHighlighted ? .selectedMenuItemTextColor : normal
    }
    let textColor = content.isStruck ? NSColor.secondaryLabelColor : .labelColor
    selection.isHidden = !isHighlighted
    icon.image = .menuSymbol(content.symbol)
    icon.contentTintColor = color(textColor)
    title.attributedStringValue = NSAttributedString(
      string: content.title,
      attributes: [
        .font: content.font,
        .foregroundColor: color(textColor),
        .strikethroughStyle: content.isStruck ? NSUnderlineStyle.single.rawValue : 0,
      ])
    subtitle.stringValue = content.subtitle ?? ""
    subtitle.isHidden = content.subtitle == nil
    subtitle.textColor = color(.secondaryLabelColor)
    note.stringValue = content.note ?? ""
    note.textColor = color(.secondaryLabelColor)
    chevron.contentTintColor = color(.labelColor)
    setAccessibilityLabel(
      [content.title, content.subtitle, content.note].compactMap(\.self).joined(separator: ", "))
  }
}
