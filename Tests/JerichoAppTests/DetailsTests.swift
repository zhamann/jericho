import AppKit
import Testing

@testable import JerichoApp

@MainActor
@Suite struct DetailsTests {
  @Test(arguments: [
    ("One\nTwo\n\nThree", "One\nTwo\nThree"),
    ("Paste <your-name> into *.example.com", "Paste <your-name> into *.example.com"),
    ("1. Open **Access**\n2. Paste `tag:ci`", "1.\tOpen Access\n2.\tPaste tag:ci"),
    ("- Rules\n  - Inbound\n\n  Then save", "•\tRules\n•\tInbound\nThen save"),
    ("Run:\n```sh\ncd widgets\n  make\n```", "Run:\ncd widgets\n  make"),
    ("| Name | Port |\n|--|--|\n| ssh | 22 |", "Name | Port\nssh | 22"),
  ])
  func readsAsText(markdown: String, text: String) {
    #expect(plain(markdown) == text)
  }

  @Test(arguments: [
    ("Open [the docs](https://example.com/docs)", "Open the docs (https://example.com/docs)"),
    ("[**example.com**](https://example.net)", "example.com (https://example.net)"),
    ("Open https://example.com/docs", "Open https://example.com/docs"),
    ("![Diagram](https://example.com/a.png)", "Diagram (https://example.com/a.png)"),
  ])
  func showsWhereLinksLead(markdown: String, text: String) {
    #expect(plain(markdown) == text)
  }

  @Test func stylesText() throws {
    let details = NSAttributedString.details("# Rules\nAdd **bold** *slanted* `code` text")
    func traits(_ word: String) throws -> NSFontDescriptor.SymbolicTraits {
      let range = (details.string as NSString).range(of: word)
      let font = details.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
      return try #require(font).fontDescriptor.symbolicTraits
    }
    #expect(try traits("Rules").contains(.bold))
    #expect(try traits("bold").contains(.bold))
    #expect(try traits("slanted").contains(.italic))
    #expect(try traits("code").contains(.monoSpace))
    #expect(try traits("text").isDisjoint(with: [.bold, .italic, .monoSpace]))
  }

  private func plain(_ markdown: String) -> String {
    NSAttributedString.details(markdown).string.replacing("\u{2028}", with: "\n")
  }
}
