import Foundation

public struct Todo: Codable, Equatable, Identifiable, Sendable {
  public let id: String
  public let title: String
  public let place: String?
  public let link: URL?
  public let details: String?
  public let values: [String]
  public let origin: Origin?
  public let createdAt: Date
  public internal(set) var doneAt: Date?

  public enum Problem: Error, Equatable, LocalizedError {
    case emptyTitle
    case unsupportedLink(String)

    public var errorDescription: String? {
      switch self {
      case .emptyTitle: "A to-do needs a title."
      case .unsupportedLink(let link):
        "\"\(link)\" can't be used as a link. Use an https address, or x-apple.systempreferences: for a System Settings pane."
      }
    }
  }

  public init(
    id: String = Todo.newID(),
    title: String,
    place: String? = nil,
    link: String? = nil,
    details: String? = nil,
    values: [String] = [],
    origin: Origin? = nil,
    createdAt: Date,
    doneAt: Date? = nil
  ) throws {
    guard let title = title.singleLine.nonEmpty else { throw Problem.emptyTitle }
    self.id = id
    self.title = title
    self.place = place?.singleLine.nonEmpty
    self.link = try link?.nonEmpty.map(Self.checkedLink)
    self.details = details?.visible.nonEmpty
    self.values = values.compactMap(\.visible.nonEmpty)
    self.origin = origin
    self.createdAt = createdAt
    self.doneAt = doneAt
  }

  private enum CodingKeys: CodingKey {
    case id, title, place, link, details, values, origin, createdAt, doneAt
  }

  public init(from decoder: any Decoder) throws {
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      id: fields.decode(String.self, forKey: .id),
      title: fields.decode(String.self, forKey: .title),
      place: fields.decodeIfPresent(String.self, forKey: .place),
      link: fields.decodeIfPresent(String.self, forKey: .link),
      details: fields.decodeIfPresent(String.self, forKey: .details),
      values: fields.decode([String].self, forKey: .values),
      origin: fields.decodeIfPresent(Origin.self, forKey: .origin),
      createdAt: fields.decode(Date.self, forKey: .createdAt),
      doneAt: fields.decodeIfPresent(Date.self, forKey: .doneAt)
    )
  }

  public static func newID() -> String {
    String((0..<6).map { _ in "23456789abcdefghjkmnpqrstuvwxyz".randomElement()! })
  }

  private static let linkSchemes: Set = ["http", "https", "x-apple.systempreferences"]

  private static func checkedLink(_ text: String) throws -> URL {
    guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
      linkSchemes.contains(scheme)
    else { throw Problem.unsupportedLink(text) }
    return url
  }
}

public struct Origin: Codable, Equatable, Sendable {
  public let project: String
  public let directory: String
  public let session: Session?

  public init(directory: URL, session: Session?) {
    self.project = projectFolder(containing: directory).path
    self.directory = directory.path
    self.session = session
  }

  public var projectName: String { URL(filePath: project).lastPathComponent }
}

extension String {
  fileprivate var nonEmpty: String? { isEmpty ? nil : self }

  fileprivate var singleLine: String {
    visible.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  fileprivate var visible: String {
    let kept = unicodeScalars.filter { scalar in
      scalar == "\n" || scalar == "\t"
        || !(scalar.properties.generalCategory == .control || scalar.properties.isBidiControl)
    }
    return String(String.UnicodeScalarView(kept)).trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
