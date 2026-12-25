import Foundation

public struct Connection: Sendable {
  public enum Problem: Error, Equatable, LocalizedError {
    case commandTaken(String)

    public var errorDescription: String? {
      switch self {
      case .commandTaken(let path):
        "\(path) belongs to something else. Move it, then connect again."
      }
    }
  }

  private let link: URL
  private let skills: [URL]

  public init(home: URL) {
    link = home.appending(path: ".local/bin/jericho")
    skills = [".claude/skills", ".agents/skills"].map {
      home.appending(path: $0).appending(path: "jericho/SKILL.md")
    }
  }

  public var isConnected: Bool {
    linkIsOurs && skills.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
  }

  public func connect(command: URL, skill: Data) throws {
    let files = FileManager.default
    if linkExists {
      guard linkIsOurs else { throw Problem.commandTaken(link.path) }
      try files.removeItem(at: link)
    }
    try files.createDirectory(
      at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
    try files.createSymbolicLink(at: link, withDestinationURL: command)
    for file in skills {
      try files.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try skill.write(to: file, options: .atomic)
    }
  }

  public func disconnect() throws {
    let files = FileManager.default
    if linkIsOurs { try files.removeItem(at: link) }
    for file in skills where files.fileExists(atPath: file.path) {
      try files.removeItem(at: file)
      let folder = file.deletingLastPathComponent()
      if try files.contentsOfDirectory(atPath: folder.path).isEmpty {
        try files.removeItem(at: folder)
      }
    }
  }

  private var linkExists: Bool {
    (try? FileManager.default.attributesOfItem(atPath: link.path)) != nil
  }

  private var linkIsOurs: Bool {
    let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)
    return destination?.hasSuffix(".app/Contents/Helpers/jericho") ?? false
  }
}
