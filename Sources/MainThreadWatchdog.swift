import Darwin
import Foundation

final class MainThreadWatchdog {
    static let shared = MainThreadWatchdog()

    private let lock = NSLock()
    private var lastHeartbeat = DispatchTime.now().uptimeNanoseconds
    private var menuTracking = false
    private var heartbeatTimer: DispatchSourceTimer?
    private var monitorTimer: DispatchSourceTimer?

    private init() {}

    func start() {
        guard heartbeatTimer == nil else { return }

        let heartbeat = DispatchSource.makeTimerSource(queue: .main)
        heartbeat.schedule(deadline: .now() + 2, repeating: 2)
        heartbeat.setEventHandler { [weak self] in self?.recordHeartbeat() }
        heartbeatTimer = heartbeat
        heartbeat.resume()

        let monitor = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))
        monitor.schedule(deadline: .now() + 10, repeating: 5)
        monitor.setEventHandler { [weak self] in self?.checkHeartbeat() }
        monitorTimer = monitor
        monitor.resume()
    }

    private func recordHeartbeat() {
        lock.lock()
        lastHeartbeat = DispatchTime.now().uptimeNanoseconds
        lock.unlock()
    }

    /// El tracking de un NSMenu ejecuta el run loop en modo de seguimiento de
    /// eventos, donde el timer de heartbeat (default mode) no se dispara. Sin
    /// esta pausa, dejar un menú abierto más de 45 s se confunde con un bloqueo
    /// del hilo principal y termina el proceso.
    func setMenuTracking(_ active: Bool) {
        lock.lock()
        menuTracking = active
        if !active {
            lastHeartbeat = DispatchTime.now().uptimeNanoseconds
        }
        lock.unlock()
    }

    private func checkHeartbeat() {
        lock.lock()
        let tracking = menuTracking
        let elapsed = DispatchTime.now().uptimeNanoseconds - lastHeartbeat
        lock.unlock()
        guard !tracking else { return }
        guard elapsed > 45_000_000_000 else { return }

        DiagnosticLogger.record(
            "main_thread_stalled",
            "elapsed_ms=\(elapsed / 1_000_000) action=exit_70")
        exit(70)
    }
}
