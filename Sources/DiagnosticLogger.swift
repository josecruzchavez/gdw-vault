import AppKit
import Darwin
import Foundation

enum DiagnosticLogger {
    private static let lock = NSLock()
    private static let directory = FileManager.default.urls(
        for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("GDWVault", isDirectory: true)
    private static let logURL = directory.appendingPathComponent("diagnostics.log")
    private static let sessionURL = directory.appendingPathComponent("diagnostics-session.json")
    private static let maxLogSize = 1_000_000

    static func appLaunched() {
        let previous = readSession()
        let priorExit: String
        if let previous {
            priorExit = previous["clean"] as? Bool == true ? "clean" : "unclean"
        } else {
            priorExit = "unknown"
        }
        let bundleID = Bundle.main.bundleIdentifier ?? "unknown"
        record("app_launch", "pid=\(ProcessInfo.processInfo.processIdentifier) ppid=\(getppid()) bundle=\(bundleID) previous_exit=\(priorExit) previous_pid=\(previous?["pid"] ?? "unknown")")
        writeSession(clean: false)
    }

    static func appWillTerminate() {
        record("app_terminate", "pid=\(ProcessInfo.processInfo.processIdentifier) reason=normal")
        writeSession(clean: true)
    }

    static func record(_ event: String, _ details: String) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let timestamp = formatter.string(from: Date())
        let line = "\(timestamp) \(sanitize(event)) \(sanitize(details))\n"
        NSLog("GDW Vault diagnostic: %@", line.trimmingCharacters(in: .newlines))

        lock.lock()
        defer { lock.unlock() }
        do {
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700])
            if !FileManager.default.fileExists(atPath: logURL.path) {
                FileManager.default.createFile(
                    atPath: logURL.path, contents: nil,
                    attributes: [.posixPermissions: 0o600])
            }
            let attributes = try FileManager.default.attributesOfItem(atPath: logURL.path)
            if (attributes[.size] as? NSNumber)?.intValue ?? 0 >= maxLogSize {
                let rotatedURL = directory.appendingPathComponent("diagnostics.log.1")
                try? FileManager.default.removeItem(at: rotatedURL)
                try FileManager.default.moveItem(at: logURL, to: rotatedURL)
                FileManager.default.createFile(
                    atPath: logURL.path, contents: nil,
                    attributes: [.posixPermissions: 0o600])
            }
            // O_APPEND: la app principal y una instancia duplicada escriben al
            // mismo archivo; una sola escritura por línea conserva el orden.
            let fd = open(logURL.path, O_WRONLY | O_CREAT | O_APPEND, S_IRUSR | S_IWUSR)
            guard fd >= 0 else {
                NSLog("GDW Vault: no se pudo abrir el registro de diagnóstico (errno %d)", errno)
                return
            }
            defer { close(fd) }
            let data = Data(line.utf8)
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                var offset = 0
                while offset < raw.count {
                    let written = Darwin.write(fd, base.advanced(by: offset), raw.count - offset)
                    if written > 0 {
                        offset += written
                    } else if written < 0 && errno == EINTR {
                        continue
                    } else {
                        break
                    }
                }
            }
        } catch {
            NSLog("GDW Vault: no se pudo escribir el registro de diagnóstico: %@", error.localizedDescription)
        }
    }

    private static func sanitize(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
    }

    static func openLog() throws {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        if !FileManager.default.fileExists(atPath: logURL.path) {
            FileManager.default.createFile(
                atPath: logURL.path, contents: nil,
                attributes: [.posixPermissions: 0o600])
        }
        guard NSWorkspace.shared.open(logURL) else {
            throw CocoaError(.fileReadNoPermission, userInfo: [NSURLErrorKey: logURL])
        }
    }

    private static func readSession() -> [String: Any]? {
        guard let data = try? Data(contentsOf: sessionURL),
              let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return value
    }

    private static func writeSession(clean: Bool) {
        lock.lock()
        defer { lock.unlock() }
        do {
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700])
            let state: [String: Any] = [
                "pid": ProcessInfo.processInfo.processIdentifier,
                "clean": clean,
                "updated_at": ISO8601DateFormatter().string(from: Date()),
            ]
            let data = try JSONSerialization.data(withJSONObject: state)
            try data.write(to: sessionURL, options: .atomic)
        } catch {
            NSLog("GDW Vault: no se pudo guardar el estado de diagnóstico: %@", error.localizedDescription)
        }
    }
}
