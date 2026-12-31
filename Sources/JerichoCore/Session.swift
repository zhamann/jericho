import Foundation

public enum Agent: String, CaseIterable, Codable, Sendable {
  case t3, codex, claude

  public var name: String { traits.name }

  fileprivate var sessionVariable: String { traits.sessionVariable }

  private var traits: (name: String, sessionVariable: String) {
    switch self {
    case .t3: ("T3 Code", "T3CODE_THREAD_ID")
    case .codex: ("Codex", "CODEX_THREAD_ID")
    case .claude: ("Claude Code", "CLAUDE_CODE_SESSION_ID")
    }
  }
}

public struct Session: Codable, Equatable, Sendable {
  public struct ID: RawRepresentable, Codable, Equatable, Sendable {
    public let rawValue: String

    public init?(rawValue: String) {
      guard rawValue.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9:_-]{0,127}/) != nil else { return nil }
      self.rawValue = rawValue
    }
  }

  public let agent: Agent
  public let id: ID

  public init?(agent: Agent, id: String) {
    guard let id = ID(rawValue: id) else { return nil }
    self.agent = agent
    self.id = id
  }

  public init?(environment: [String: String]) {
    let sessions = Agent.allCases.lazy.compactMap { agent in
      environment[agent.sessionVariable].flatMap { Session(agent: agent, id: $0) }
    }
    guard let session = sessions.first else { return nil }
    self = session
  }
}
