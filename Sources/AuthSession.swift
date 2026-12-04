import Foundation
import LocalAuthentication

enum PermissiveSessionScope: String {
    case sshEdit = "ssh_edit"
    case databaseEdit = "database_edit"
}

struct PermissiveSessionGrant {
    let account: String
    let connectionName: String
    let scope: PermissiveSessionScope
}

/// Caché de autorización Touch ID para reducir la frecuencia de prompts.
/// Tras un Touch ID exitoso, las llamadas siguientes dentro de la ventana de
/// gracia (15 min) no vuelven a pedirlo. El contador permite auditar cuántos
/// prompts se pidieron y cuántos se ahorraron en la sesión del servidor MCP.
final class AuthSession {
    static let shared = AuthSession()
    static let minimumPermissiveSessionDurationMinutes = 1
    static let defaultPermissiveSessionDurationMinutes = 15
    static let maximumPermissiveSessionDurationMinutes = 60

    private let lock = NSRecursiveLock()
    private(set) var prompts = 0
    private(set) var cachedUses = 0
    private(set) var denials = 0
    private var lastAuth: Date?
    private var sensitiveReadAuthorizations: [String: Date] = [:]
    private struct PermissiveSession {
        let grants: [PermissiveSessionGrant]
        let expiresAt: Date
    }
    private var permissiveSession: PermissiveSession?
    private let toolAuditKey = "mx.gdw.vault.auth-session-audit"

    /// Secretos usados recientemente por acciones del usuario: la ventana de
    /// gracia de 15 min define qué secretos se re-sincronizan a iCloud.
    private var secretUsage: [String: Date] = [:]

    /// Registra el uso reciente de un secreto para una posible exportación cifrada.
    func markSecretUsed(account: String) {
        synchronized { secretUsage[account] = Date() }
    }

    /// Cuentas con secreto usado dentro de la ventana de gracia.
    func recentlyUsedAccounts() -> [String] {
        synchronized {
            let cutoff = Date().addingTimeInterval(-window)
            return secretUsage.filter { $0.value > cutoff }.map { $0.key }
        }
    }

    /// Ventana de gracia para consultas de solo lectura.
    let window: TimeInterval = 900

    var isValid: Bool {
        synchronized {
            guard let lastAuth else { return false }
            return Date().timeIntervalSince(lastAuth) < window
        }
    }

    /// Pide Touch ID solo si la caché expiró. Devuelve true si hay autorización.
    @discardableResult
    func authorize(reason: String) -> Bool {
        synchronized {
            if isValid {
                cachedUses += 1
                return true
            }
            return forceAuthorize(reason: reason)
        }
    }

    /// Autoriza lecturas sensibles con una ventana independiente por conexión.
    /// No reutiliza la autorización de una lectura normal para elevar permisos.
    @discardableResult
    func authorizeSensitiveRead(account: String, reason: String, at now: Date = Date()) -> Bool {
        synchronized {
            if !account.isEmpty,
               hasSensitiveReadAuthorization(account: account, at: now) {
                cachedUses += 1
                return true
            }
            guard forceAuthorize(reason: reason) else { return false }
            if !account.isEmpty {
                let expiredAccounts = sensitiveReadAuthorizations.compactMap { account, authorizedAt in
                    let elapsed = now.timeIntervalSince(authorizedAt)
                    return elapsed < 0 || elapsed >= window ? account : nil
                }
                for expiredAccount in expiredAccounts {
                    sensitiveReadAuthorizations.removeValue(forKey: expiredAccount)
                }
                sensitiveReadAuthorizations[account] = now
            }
            return true
        }
    }

    @discardableResult
    func startPermissiveSession(grants: [PermissiveSessionGrant],
                                durationMinutes: Int = AuthSession.defaultPermissiveSessionDurationMinutes,
                                reason: String, at now: Date = Date()) -> Bool {
        synchronized {
            guard !grants.isEmpty,
                  grants.allSatisfy({ !$0.account.isEmpty }),
                  (AuthSession.minimumPermissiveSessionDurationMinutes...AuthSession.maximumPermissiveSessionDurationMinutes)
                    .contains(durationMinutes) else { return false }
            permissiveSession = nil
            prompts += 1
            guard TouchId.authorizeSync(reason: reason) else {
                denials += 1
                return false
            }
            permissiveSession = PermissiveSession(
                grants: grants,
                expiresAt: now.addingTimeInterval(TimeInterval(durationMinutes * 60)))
            return true
        }
    }

    @discardableResult
    func authorizeRemoteMutation(account: String, scope: PermissiveSessionScope,
                                 reason: String, at now: Date = Date()) -> Bool {
        synchronized {
            if let session = permissiveSession {
                let remaining = session.expiresAt.timeIntervalSince(now)
                if remaining <= 0 {
                    permissiveSession = nil
                    setToolAudit("La sesión permisible venció; se solicitó autenticación para esta operación.")
                } else if let grant = session.grants.first(where: {
                    $0.account == account && $0.scope == scope
                }) {
                    cachedUses += 1
                    setToolAudit(
                        "Huella omitida por sesión permisible (conexión «\(grant.connectionName)», permiso \(scope.rawValue); vence en \(Int(remaining.rounded(.up))) s)."
                    )
                    return true
                }
            }
            return forceAuthorize(reason: reason, at: now)
        }
    }

    func beginToolCall() {
        Thread.current.threadDictionary.removeObject(forKey: toolAuditKey)
    }

    private func setToolAudit(_ message: String) {
        Thread.current.threadDictionary[toolAuditKey] = message as NSString
    }

    func hasSensitiveReadAuthorization(account: String, at now: Date = Date()) -> Bool {
        synchronized {
            guard !account.isEmpty,
                  let authorizedAt = sensitiveReadAuthorizations[account] else { return false }
            let elapsed = now.timeIntervalSince(authorizedAt)
            return elapsed >= 0 && elapsed < window
        }
    }

    /// Siempre pide Touch ID (operaciones destructivas) y refresca la ventana.
    @discardableResult
    func forceAuthorize(reason: String, at now: Date = Date()) -> Bool {
        synchronized {
            prompts += 1
            let granted = TouchId.authorizeSync(reason: reason)
            if granted {
                lastAuth = now
            } else {
                denials += 1
            }
            return granted
        }
    }

    func reset() {
        synchronized {
            prompts = 0
            cachedUses = 0
            denials = 0
            lastAuth = nil
            sensitiveReadAuthorizations.removeAll()
            permissiveSession = nil
        }
    }

    /// Resumen de auditoría para incluir en las respuestas del MCP.
    func statsDescription() -> String {
        synchronized {
            if prompts == 0 && cachedUses == 0 {
                return "sin prompts esta sesión"
            }
            var parts = ["Touch ID pedido \(prompts) \(prompts == 1 ? "vez" : "veces")"]
            if cachedUses > 0 {
                parts.append("\(cachedUses) llamadas reutilizaron la autorización (ventana \(Int(window / 60)) min)")
            }
            if let audit = Thread.current.threadDictionary[toolAuditKey] as? String {
                parts.append(audit)
            }
            if denials > 0 {
                parts.append("\(denials) rechazos")
            }
            return parts.joined(separator: ", ")
        }
    }

    private func synchronized<T>(_ action: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return action()
    }
}
