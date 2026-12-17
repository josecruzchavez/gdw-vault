import Foundation
import LocalAuthentication

enum TouchId {
    private static let synchronousAuthorizationLock = NSLock()

    /// Pide Touch ID (o password del equipo como fallback) antes de ejecutar una acción sensible.
    static func authorize(reason: String, completion: @escaping (Bool) -> Void) {
        let context = LAContext()
        var error: NSError?
        let pid = ProcessInfo.processInfo.processIdentifier
        let bundleID = Bundle.main.bundleIdentifier ?? "unknown"

        // deviceOwnerAuthentication permite Touch ID o la contraseña del equipo.
        // deviceOwnerAuthenticationWithBiometrics rechaza el fallback de
        // contraseña con LAError.userFallback (-3), por eso no se usa aquí.
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            DiagnosticLogger.record(
                "touchid_evaluate_begin",
                "pid=\(pid) bundle=\(bundleID) policy=device_owner main_thread=\(Thread.isMainThread)")
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, evaluationError in
                let nsError = evaluationError as NSError?
                DiagnosticLogger.record(
                    "touchid_evaluate_end",
                    "pid=\(pid) bundle=\(bundleID) policy=device_owner success=\(success) error_domain=\(nsError?.domain ?? "none") error_code=\(nsError?.code ?? 0)")
                completion(success)
            }
        } else {
            // Sin biometría ni password configurado: rechazar (equipo sin protección).
            DiagnosticLogger.record(
                "touchid_unavailable",
                "pid=\(pid) bundle=\(bundleID) error_domain=\(error?.domain ?? "none") error_code=\(error?.code ?? 0)")
            completion(false)
        }
    }

    static func authorizeSync(reason: String, timeout: TimeInterval = 60) -> Bool {
        let lockStarted = DispatchTime.now().uptimeNanoseconds
        synchronousAuthorizationLock.lock()
        defer { synchronousAuthorizationLock.unlock() }
        let lockWaitMs = (DispatchTime.now().uptimeNanoseconds - lockStarted) / 1_000_000
        if lockWaitMs >= 100 {
            DiagnosticLogger.record(
                "touchid_lock_wait",
                "pid=\(ProcessInfo.processInfo.processIdentifier) duration_ms=\(lockWaitMs)")
        }

        let semaphore = DispatchSemaphore(value: 0)
        var granted = false
        authorize(reason: reason) { success in
            granted = success
            semaphore.signal()
        }
        let waitResult = semaphore.wait(timeout: .now() + timeout)
        if waitResult == .timedOut {
            DiagnosticLogger.record(
                "touchid_timeout",
                "pid=\(ProcessInfo.processInfo.processIdentifier) timeout_s=\(timeout)")
        }
        return granted
    }
}
