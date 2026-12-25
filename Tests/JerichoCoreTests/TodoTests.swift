import Foundation
import Testing

@testable import JerichoCore

@Suite struct TodoTests {
  @Test(arguments: [
    "file:///etc/passwd", "javascript:alert(1)", "example.com", "ssh://example.com",
  ])
  func rejectsLinksThatAreNotPagesOrSettings(link: String) {
    #expect(throws: Todo.Problem.unsupportedLink(link)) {
      try Todo(title: "Open it", link: link, createdAt: noon)
    }
  }

  @Test func removesCharactersThatHideWhatWillBePasted() throws {
    let todo = try Todo(
      title: "Approve\u{202E} the\u{1B}[2K\nrequest", values: ["safe\u{0}\u{202E}value"],
      createdAt: noon)
    #expect(todo.title == "Approve the[2K request")
    #expect(todo.values == ["safevalue"])
  }

  @Test func checksWhatItReadsFromFiles() throws {
    let link = "https://example.com"
    let data = try JSONEncoder().encode(Todo(title: "Open it", link: link, createdAt: noon))
    let tampered = try #require(String(data: data, encoding: .utf8))
      .replacing("https:\\/\\/example.com", with: "file:\\/\\/\\/etc")
    #expect(throws: Todo.Problem.self) {
      try JSONDecoder().decode(Todo.self, from: Data(tampered.utf8))
    }
  }

  @Test(arguments: [
    ["gh", "p_a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1"],
    ["sk", "-example-b2b2b2b2b2b2b2b2b2b2b2b2"],
    ["-----BEGIN ", "RSA PRIVATE KEY-----"],
    ["postgres://app:", "hunter2@db.example.com/app"],
  ])
  func recognizesSecrets(parts: [String]) {
    #expect(containsSecret("Paste \(parts.joined()) here"))
  }

  @Test(arguments: [
    "https://app.example.com/callback", "tag:ci", "GOOGLE_CLIENT_SECRET",
    "git@github.com:example/widgets",
    "Copy the key from 1Password, under Stripe",
  ])
  func allowsOrdinaryValues(text: String) {
    #expect(!containsSecret(text))
  }
}
