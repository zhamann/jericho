import AppKit

extension NSAttributedString {
  static func details(_ markdown: String) -> NSAttributedString {
    let options = AttributedString.MarkdownParsingOptions(
      failurePolicy: .returnPartiallyParsedIfPossible)
    let source =
      (try? AttributedString(markdown: markdown, options: options)) ?? AttributedString(markdown)
    let details = NSMutableAttributedString()
    var markedItems: Set<Int> = []
    var previousRow: Int?
    for (intent, range) in source.runs[\.presentationIntent] {
      let block = Block(intent)
      let startsItem = block.item.map { markedItems.insert($0).inserted } ?? false
      let isFirst = details.length == 0
      let continuesRow = block.row != nil && block.row == previousRow
      let text = NSMutableAttributedString(
        string: (isFirst ? "" : continuesRow ? " | " : "\n") + (startsItem ? block.marker : ""),
        attributes: [.font: NSFont.menuFont(ofSize: 0)])
      text.append(block.text(source[range]))
      text.addAttributes(
        [
          .paragraphStyle: block.style(startsItem: startsItem, isFirst: isFirst),
          .foregroundColor: NSColor.labelColor,
        ], range: NSRange(location: 0, length: text.length))
      details.append(text)
      previousRow = block.row
    }
    return details
  }
}

private struct Block {
  private static let indent: CGFloat = 20
  private static let lineBreak = "\u{2028}"

  private(set) var item: Int?
  private(set) var marker = ""
  private(set) var row: Int?
  private var depth = 0
  private var isBold = false
  private var isCode = false

  init(_ intent: PresentationIntent?) {
    var ordinal = 0
    for component in intent?.components ?? [] {
      switch component.kind {
      case .listItem(let number):
        item = item ?? component.identity
        ordinal = number
        depth += 1
      case .orderedList where marker.isEmpty: marker = "\(ordinal).\t"
      case .unorderedList where marker.isEmpty: marker = "•\t"
      case .blockQuote: depth += 1
      case .header: isBold = true
      case .codeBlock: isCode = true
      case .tableHeaderRow:
        row = component.identity
        isBold = true
      case .tableRow: row = component.identity
      default: break
      }
    }
  }

  func style(startsItem: Bool, isFirst: Bool) -> NSParagraphStyle {
    let style = NSMutableParagraphStyle()
    style.headIndent = CGFloat(depth) * Self.indent
    style.firstLineHeadIndent = style.headIndent - (startsItem ? Self.indent : 0)
    style.tabStops = [NSTextTab(textAlignment: .left, location: style.headIndent)]
    style.paragraphSpacingBefore = isFirst ? 0 : startsItem ? 3 : 6
    return style
  }

  func text(_ source: AttributedSubstring) -> NSAttributedString {
    let text = NSMutableAttributedString()
    for (link, image, range) in source.runs[\.link, \.imageURL] {
      for run in source[range].runs {
        text.append(styled(String(source[run.range].characters), run.inlinePresentationIntent))
      }
      let label = String(source[range].characters)
      if let address = (link ?? image)?.absoluteString,
        ![label, "http://\(label)", "mailto:\(label)"].contains(address)
      {
        text.append(styled(" (\(address))", nil))
      }
    }
    return text
  }

  private func styled(_ text: String, _ intent: InlinePresentationIntent?) -> NSAttributedString {
    let intent = intent ?? []
    let isBreak = !intent.isDisjoint(with: [.softBreak, .lineBreak])
    let lines = text.trimmingCharacters(in: .newlines).replacing("\n", with: Self.lineBreak)
    return NSAttributedString(
      string: isBreak ? Self.lineBreak : lines,
      attributes: [
        .font: font(intent),
        .strikethroughStyle: intent.contains(.strikethrough) ? NSUnderlineStyle.single.rawValue : 0,
      ])
  }

  private func font(_ intent: InlinePresentationIntent) -> NSFont {
    let isBold = isBold || intent.contains(.stronglyEmphasized)
    if isCode || intent.contains(.code) {
      return .monospacedSystemFont(ofSize: 12, weight: isBold ? .bold : .regular)
    }
    let base = NSFont.menuFont(ofSize: 0)
    var traits = base.fontDescriptor.symbolicTraits
    if isBold { traits.insert(.bold) }
    if intent.contains(.emphasized) { traits.insert(.italic) }
    return NSFont(descriptor: base.fontDescriptor.withSymbolicTraits(traits), size: 0) ?? base
  }
}
