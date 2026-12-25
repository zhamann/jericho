import Foundation

public enum Agent: String, Codable, Sendable {
  case claude, codex, t3

  public var name: String {
    switch self {
    case .claude: "Claude Code"
    case .codex: "Codex"
    case .t3: "T3 Code"
    }
  }
}

public struct Session: Codable, Equatable, Sendable {
  public let agent: Agent
  public let id: String

  public init?(agent: Agent, id: String) {
    guard id.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9:_-]{0,127}/) != nil else { return nil }
    self.agent = agent
    self.id = id
  }

  public init?(environment: [String: String]) {
    let variables: [(String, Agent)] = [
      ("T3CODE_THREAD_ID", .t3), ("CODEX_THREAD_ID", .codex), ("CLAUDE_CODE_SESSION_ID", .claude),
    ]
    for (variable, agent) in variables {
      if let id = environment[variable], let session = Session(agent: agent, id: id) {
        self = session
        return
      }
    }
    return nil
  }

  private enum CodingKeys: CodingKey { case agent, id }

  public init(from decoder: any Decoder) throws {
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    guard
      let session = try Session(
        agent: fields.decode(Agent.self, forKey: .agent),
        id: fields.decode(String.self, forKey: .id))
    else {
      throw DecodingError.dataCorruptedError(
        forKey: .id, in: fields, debugDescription: "Not a session ID")
    }
    self = session
  }
}
