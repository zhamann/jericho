import AppKit

final class MenuRow: NSView {
  enum Mark: String {
    case open = "circle"
    case done = "checkmark.circle.fill"
    case value = "doc.on.doc"
    case copied = "checkmark"
  }

  struct Button {
    let title: String
    let click: @MainActor () -> Void
  }

  enum Accessory {
    case none, chevron
    case button(Button)
    case note(String)
  }

  struct Content {
    var mark: Mark
    let title: String
    var font = NSFont.menuFont(ofSize: 0)
    var subtitle: String?
    var accessory = Accessory.none
  }

  static let width: CGFloat = 350
  private static let textInset: CGFloat = 40

  var content: Content { didSet { render() } }
  var isHighlighted = false { didSet { render() } }

  private let click: @MainActor (MenuRow) -> Void
  private let selection = NSVisualEffectView()
  private let icon = NSImageView()
  private let title = NSTextField(wrappingLabelWithString: "")
  private let subtitle = NSTextField(labelWithString: "")
  private let note = NSTextField(labelWithString: "")
  private let chevron = NSImageView()
  private let pushButton = NSButton()

  init(_ content: Content, click: @escaping @MainActor (MenuRow) -> Void) {
    self.content = content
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
    let width =
      switch content.accessory {
      case .none, .note: bounds.width
      case .chevron, .button: Self.textInset
      }
    let target = NSRect(x: 0, y: 0, width: width, height: bounds.height)
    if target.contains(convert(event.locationInWindow, from: nil)) { click(self) }
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func hitTest(_ point: NSPoint) -> NSView? {
    guard let hit = super.hitTest(point) else { return nil }
    return hit.isDescendant(of: pushButton) ? hit : self
  }

  override func accessibilityPerformPress() -> Bool {
    click(self)
    return true
  }

  @objc private func pressButton() {
    if case .button(let button) = content.accessory { button.click() }
  }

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
    layOut()
    title.preferredMaxLayoutWidth = Self.width - Self.textInset - buildAccessory()
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
  }

  private func layOut() {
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
  }

  private func buildAccessory() -> CGFloat {
    switch content.accessory {
    case .none:
      return 16
    case .chevron:
      chevron.image = NSImage(systemSymbolName: "chevron.right", accessibilityDescription: nil)
      chevron.symbolConfiguration = .init(pointSize: 11, weight: .bold)
      return place(chevron, width: 8, margin: 20)
    case .button(let button):
      pushButton.title = button.title
      pushButton.bezelStyle = .push
      pushButton.controlSize = .small
      pushButton.font = .systemFont(ofSize: 11, weight: .medium)
      pushButton.target = self
      pushButton.action = #selector(pressButton)
      return place(pushButton, width: pushButton.fittingSize.width, margin: 16)
    case .note:
      note.font = .menuFont(ofSize: 11)
      note.alignment = .right
      return place(note, width: 40, margin: 16)
    }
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
    let isDone = content.mark == .done
    let textColor = isDone ? NSColor.secondaryLabelColor : .labelColor
    selection.isHidden = !isHighlighted
    icon.image = .menuSymbol(content.mark.rawValue)
    icon.contentTintColor = color(textColor)
    title.attributedStringValue = NSAttributedString(
      string: content.title,
      attributes: [
        .font: content.font,
        .foregroundColor: color(textColor),
        .strikethroughStyle: isDone ? NSUnderlineStyle.single.rawValue : 0,
      ])
    subtitle.stringValue = content.subtitle ?? ""
    subtitle.isHidden = content.subtitle == nil
    subtitle.textColor = color(.secondaryLabelColor)
    if case .note(let text) = content.accessory { note.stringValue = text }
    note.textColor = color(.secondaryLabelColor)
    chevron.contentTintColor = color(.labelColor)
    setAccessibilityLabel(
      [content.title, content.subtitle ?? "", note.stringValue].filter { !$0.isEmpty }
        .joined(separator: ", "))
  }
}
