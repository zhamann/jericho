import Foundation

public func containsSecret(_ text: String) -> Bool {
  let patterns = [
    "-----BEGIN [A-Z ]*PRIVATE KEY-----",
    "\\bgh[opusr]_[A-Za-z0-9]{36}",
    "\\bgithub_pat_[A-Za-z0-9_]{40}",
    "\\bsk-[A-Za-z0-9_-]{20}",
    "\\b[sr]k_(live|test)_[A-Za-z0-9]{16}",
    "\\bwhsec_[A-Za-z0-9]{16}",
    "\\bAKIA[0-9A-Z]{16}\\b",
    "\\bAIza[A-Za-z0-9_-]{35}",
    "\\bxox[abeprs]-[A-Za-z0-9-]{10}",
    "\\bnpm_[A-Za-z0-9]{36}",
    "\\btskey-[a-z]+-[A-Za-z0-9-]{10}",
    "\\beyJ[A-Za-z0-9_-]{10,}\\.eyJ[A-Za-z0-9_-]{10,}\\.",
    "://[^/\\s:@]+:[^/\\s@]+@",
  ]
  return patterns.contains { text.range(of: $0, options: .regularExpression) != nil }
}
