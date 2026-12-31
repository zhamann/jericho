import SwiftUI

final class MenuRow: NSView {
  enum Mark: String {
    case open = "circle"
    case done = "checkmark.circle.fill"
    case value = "doc.on.doc"
    case copied = "checkmark"
  }

  enum Accessory {
    case none, chevron
    case note(String)

    var note: String? {
      if case .note(let text) = self { text } else { nil }
    }
  }

  struct Content {
    var mark: Mark
    let title: String
    var font = NSFont.menuFont(ofSize: 0)
    var subtitle: String?
    var accessory = Accessory.none
  }

  static let width: CGFloat = 350
  fileprivate static let textInset: CGFloat = 40

  var content: Content { didSet { render() } }
  var isHighlighted = false { didSet { render() } }

  private let click: @MainActor (MenuRow) -> Void
  private let selection = NSVisualEffectView()
  private let face: NSHostingView<Face>

  init(_ content: Content, click: @escaping @MainActor (MenuRow) -> Void) {
    self.content = content
    self.click = click
    let face = Face(content: content, isHighlighted: false)
    self.face = NSHostingView(rootView: face)
    let size = NSHostingView(rootView: face.frame(width: Self.width)).fittingSize
    super.init(frame: NSRect(origin: .zero, size: size))
    selection.material = .selection
    selection.isEmphasized = true
    selection.state = .active
    selection.wantsLayer = true
    selection.layer?.cornerRadius = 7
    selection.layer?.cornerCurve = .continuous
    fill(with: selection, inset: 5)
    fill(with: self.face, inset: 0)
    autoresizingMask = .width
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
    render()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError() }

  override func mouseDown(with event: NSEvent) {}

  override func mouseUp(with event: NSEvent) {
    let width =
      switch content.accessory {
      case .none, .note: bounds.width
      case .chevron: Self.textInset
      }
    let target = NSRect(x: 0, y: 0, width: width, height: bounds.height)
    if target.contains(convert(event.locationInWindow, from: nil)) { click(self) }
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func hitTest(_ point: NSPoint) -> NSView? {
    super.hitTest(point) == nil ? nil : self
  }

  override func accessibilityPerformPress() -> Bool {
    click(self)
    return true
  }

  private func fill(with view: NSView, inset: CGFloat) {
    view.frame = bounds.insetBy(dx: inset, dy: 0)
    view.autoresizingMask = [.width, .height]
    addSubview(view)
  }

  private func render() {
    selection.isHidden = !isHighlighted
    face.rootView = Face(content: content, isHighlighted: isHighlighted)
    setAccessibilityLabel(
      [content.title, content.subtitle, content.accessory.note].compactMap(\.self)
        .joined(separator: ", "))
  }
}

private struct Face: View {
  let content: MenuRow.Content
  let isHighlighted: Bool

  var body: some View {
    HStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 0) {
        Image(nsImage: .menuSymbol(content.mark.rawValue) ?? NSImage())
          .frame(width: 32, height: 1)
          .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4.5 }
        VStack(alignment: .leading, spacing: 0) {
          Text(content.title).font(Font(content.font)).strikethrough(isDone).lineLimit(4)
          if let subtitle = content.subtitle { small(subtitle) }
        }
        Spacer(minLength: 0)
        if let note = content.accessory.note { small(note).frame(width: 50, alignment: .trailing) }
      }
      if case .chevron = content.accessory {
        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
          .foregroundStyle(color(.labelColor))
          .frame(width: 8).padding(.leading, 10).padding(.trailing, 4)
      }
    }
    .foregroundStyle(color(isDone ? .secondaryLabelColor : .labelColor))
    .padding(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 16))
    .accessibilityHidden(true)
  }

  private var isDone: Bool { content.mark == .done }

  private func small(_ text: String) -> some View {
    Text(text).font(Font(NSFont.menuFont(ofSize: 11))).lineLimit(1)
      .foregroundStyle(color(.secondaryLabelColor))
  }

  private func color(_ normal: NSColor) -> Color {
    Color(nsColor: isHighlighted ? .selectedMenuItemTextColor : normal)
  }
}
