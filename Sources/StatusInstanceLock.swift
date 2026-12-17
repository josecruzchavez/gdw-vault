import Darwin
import Foundation

enum StatusInstanceLock {
    private static var descriptor: Int32 = -1

    static func acquire() -> Bool {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GDWVault", isDirectory: true)
        let pid = ProcessInfo.processInfo.processIdentifier
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            DiagnosticLogger.record(
                "instance_lock_error",
                "stage=directory pid=\(pid) errno=\(errno) error=\(error.localizedDescription)")
            NSLog("GDW Vault: no se pudo preparar el directorio de instancia: %@", error.localizedDescription)
            return false
        }

        let path = directory.appendingPathComponent("status-ui.lock").path
        let fd = open(path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard fd >= 0 else {
            DiagnosticLogger.record(
                "instance_lock_error",
                "stage=open pid=\(pid) errno=\(errno)")
            NSLog("GDW Vault: no se pudo abrir el bloqueo de instancia (errno %d)", errno)
            return false
        }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let lockErrno = errno
            let holderPID = readHolderPID(path)
            DiagnosticLogger.record(
                "instance_lock_busy",
                "pid=\(pid) errno=\(lockErrno) holder_pid=\(holderPID)")
            close(fd)
            return false
        }
        descriptor = fd
        writeHolderPID(fd, pid: pid)
        DiagnosticLogger.record("instance_lock_acquired", "pid=\(pid)")
        return true
    }

    private static func writeHolderPID(_ fd: Int32, pid: Int32) {
        let text = "\(pid)\n"
        _ = ftruncate(fd, 0)
        _ = lseek(fd, 0, SEEK_SET)
        text.withCString { pointer in
            _ = Darwin.write(fd, pointer, strlen(pointer))
        }
        _ = fsync(fd)
    }

    private static func readHolderPID(_ path: String) -> String {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
            return "unknown"
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "unknown" : trimmed
    }
}
