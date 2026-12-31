import CoreServices
import Foundation

@MainActor
final class FolderWatcher {
  private final class Callback: Sendable {
    let run: @MainActor @Sendable () -> Void
    init(_ run: @escaping @MainActor @Sendable () -> Void) { self.run = run }
  }

  private let stream: FSEventStreamRef

  init(paths: [String], onChange: @escaping @MainActor @Sendable () -> Void) throws {
    let callback = Callback(onChange)
    var context = FSEventStreamContext(
      version: 0, info: Unmanaged.passRetained(callback).toOpaque(), retain: nil, release: nil,
      copyDescription: nil)
    let created = FSEventStreamCreate(
      nil,
      { _, info, _, _, _, _ in
        guard let info else { return }
        let callback = Unmanaged<Callback>.fromOpaque(info).takeUnretainedValue()
        MainActor.assumeIsolated { callback.run() }
      },
      &context, paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
      0.2, FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents))
    guard let created else { throw CocoaError(.fileReadUnknown) }
    stream = created
    FSEventStreamSetDispatchQueue(stream, .main)
    FSEventStreamStart(stream)
  }
}
