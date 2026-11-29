import Foundation

// Diagnostic logging — off by default, enabled per-machine via:
//   defaults write cc.jorviksoftware.Glyphary debugLogging -bool YES
//   defaults delete cc.jorviksoftware.Glyphary debugLogging   # turn off
// When on, timestamped lines are appended to
//   ~/Library/Logs/Glyphary/glyphary.log
// and the run before the last rotation is kept in glyphary.log.1.
//
// Never write to Console/stderr or /tmp. This mirrors the Jorvik logging
// convention: a symlink-safe append to a 0700 directory, gated behind a
// UserDefaults flag read on every call.
//
// What it records: copies, favorite toggles, font switches and launch counts.
// All of it is public Unicode data, nothing from the user's documents.
private let glLogDirectory: URL = FileManager.default
    .urls(for: .libraryDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("Logs", isDirectory: true)
    .appendingPathComponent("Glyphary", isDirectory: true)
private let glLogPath = glLogDirectory.appendingPathComponent("glyphary.log").path
private let glPreviousLogPath = glLogDirectory.appendingPathComponent("glyphary.log.1").path

private let glLogQueue = DispatchQueue(label: "cc.jorviksoftware.Glyphary.log")
private let glLogFmt: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    return f
}()

/// Rotate once the live log passes this many bytes, keeping one previous
/// generation, so the logs can never occupy more than twice this figure.
///
/// 4 MB by default, as in MenuTidy and Nomen. Glyphary is quiet when idle; a
/// heavy browsing session writes a line per copy or toggle, so 4 MB holds a
/// long day. A knob, because a tuning session may want more:
///
///     defaults write cc.jorviksoftware.Glyphary debugLogMaxBytes -int 20971520
private var glLogMaxBytes: Int {
    let stored = UserDefaults.standard.integer(forKey: "debugLogMaxBytes")
    return stored > 0 ? stored : 4 * 1024 * 1024
}

/// Takes its message as an autoclosure, so a disabled call builds no string.
func glLog(_ msg: @autoclosure () -> String) {
    guard UserDefaults.standard.bool(forKey: "debugLogging") else { return }
    let line = "\(glLogFmt.string(from: Date()))  \(msg())\n"
    let limit = glLogMaxBytes
    glLogQueue.async {
        glAppend(line)
        // One process and one serial queue write this file, so the size read
        // here is the file just written to, and nothing can rotate it in
        // between.
        var info = stat()
        guard stat(glLogPath, &info) == 0, info.st_size >= limit else { return }
        unlink(glPreviousLogPath)
        guard rename(glLogPath, glPreviousLogPath) == 0 else { return }
        glAppend("\(glLogFmt.string(from: Date()))  log rotated at \(info.st_size) bytes; the run before this is in glyphary.log.1\n")
    }
}

/// Appends one line. Runs on `glLogQueue` only.
private func glAppend(_ line: String) {
    guard let data = line.data(using: .utf8) else { return }
    try? FileManager.default.createDirectory(at: glLogDirectory, withIntermediateDirectories: true,
                                             attributes: [.posixPermissions: 0o700])
    // O_NOFOLLOW + 0700 parent dir closes the symlink-attack vector.
    let fd = open(glLogPath, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW, 0o600)
    guard fd >= 0 else { return }
    defer { close(fd) }
    data.withUnsafeBytes { _ = write(fd, $0.baseAddress, $0.count) }
}
