import Foundation

public struct Connection: Sendable {
  struct CommandTaken: LocalizedError, Equatable {
    let path: String
    var errorDescription: String? {
      "\(path) belongs to something else. Move it, then connect again."
    }
  }

  private enum LinkOwner {
    case nobody, jericho, someoneElse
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
    linkOwner == .jericho && skills.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
  }

  public func connect(command: URL, skill: Data) throws {
    let files = FileManager.default
    switch linkOwner {
    case .nobody: break
    case .jericho: try files.removeItem(at: link)
    case .someoneElse: throw CommandTaken(path: link.path)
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
    if linkOwner == .jericho { try files.removeItem(at: link) }
    for file in skills where files.fileExists(atPath: file.path) {
      try files.removeItem(at: file)
      let folder = file.deletingLastPathComponent()
      if try files.contentsOfDirectory(atPath: folder.path).isEmpty {
        try files.removeItem(at: folder)
      }
    }
  }

  private var linkOwner: LinkOwner {
    let files = FileManager.default
    guard (try? files.attributesOfItem(atPath: link.path)) != nil else { return .nobody }
    let destination = try? files.destinationOfSymbolicLink(atPath: link.path)
    return destination?.hasSuffix(".app/Contents/Helpers/jericho") == true ? .jericho : .someoneElse
  }
}
