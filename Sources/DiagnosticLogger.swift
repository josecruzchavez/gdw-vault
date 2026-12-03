import AppKit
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
        record("app_launch", "pid=\(ProcessInfo.processInfo.processIdentifier) previous_exit=\(priorExit) previous_pid=\(previous?["pid"] ?? "unknown")")
        writeSession(clean: false)
    }

    static func appWillTerminate() {
        record("app_terminate", "pid=\(ProcessInfo.processInfo.processIdentifier) reason=normal")
        writeSession(clean: true)
    }

    static func record(_ event: String, _ details: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let line = "\(timestamp) \(event) \(details)\n"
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
            let handle = try FileHandle(forWritingTo: logURL)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(line.utf8))
        } catch {
            NSLog("GDW Vault: no se pudo escribir el registro de diagnóstico: %@", error.localizedDescription)
        }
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
