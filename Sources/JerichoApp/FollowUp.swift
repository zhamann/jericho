import JerichoCore

enum FollowUp {
  case untold, due, resuming, resumed, copied

  func status(of agent: String) -> String? {
    switch self {
    case .due: nil
    case .untold: "\(agent) hasn't been told"
    case .resuming: "Resuming \(agent)…"
    case .resumed: "\(agent) resumed"
    case .copied: "Message copied to paste in its chat"
    }
  }
}

extension [Todo] {
  var agentName: String { first?.origin?.session?.agent.name ?? "The agent" }
}
