import Foundation

enum TouchId {
    static var nextResult = true
    static var promptCount = 0

    static func authorizeSync(reason: String) -> Bool {
        promptCount += 1
        return nextResult
    }
}

final class Store {
    static let shared = Store()

    func applyPendingSecretUpdate(account: String) {}
}

@main
struct AuthSessionTests {
    static func main() {
        let session = AuthSession()
        let start = Date(timeIntervalSince1970: 1_000)

        precondition(session.authorizeSensitiveRead(account: "connection-1",
                                                    reason: "test", at: start))
        precondition(TouchId.promptCount == 1)
        precondition(session.authorizeSensitiveRead(account: "connection-1",
                                                    reason: "test", at: start.addingTimeInterval(899)))
        precondition(TouchId.promptCount == 1)
        precondition(session.cachedUses == 1)

        precondition(session.authorizeSensitiveRead(account: "connection-2",
                                                    reason: "test", at: start.addingTimeInterval(10)))
        precondition(TouchId.promptCount == 2)

        precondition(session.authorizeSensitiveRead(account: "connection-1",
                                                    reason: "test", at: start.addingTimeInterval(900)))
        precondition(TouchId.promptCount == 3)

        TouchId.nextResult = false
        precondition(!session.authorizeSensitiveRead(account: "connection-3",
                                                     reason: "test", at: start))
        precondition(!session.hasSensitiveReadAuthorization(account: "connection-3", at: start))

        TouchId.nextResult = true
        let permissionSession = AuthSession()
        let permissionStart = Date(timeIntervalSince1970: 2_000)
        precondition(permissionSession.startPermissiveSession(grants: [
            PermissiveSessionGrant(
                account: "connection-ssh",
                connectionName: "Servidor de prueba",
                scope: .sshEdit),
            PermissiveSessionGrant(
                account: "connection-db",
                connectionName: "Base de prueba",
                scope: .databaseEdit),
        ],
            reason: "test",
            at: permissionStart))
        let promptsAfterStart = TouchId.promptCount
        precondition(permissionSession.authorize(reason: "generic read"))
        precondition(TouchId.promptCount == promptsAfterStart + 1)

        precondition(permissionSession.authorizeRemoteMutation(
            account: "another-connection",
            scope: .sshEdit,
            reason: "test",
            at: permissionStart.addingTimeInterval(100)))
        precondition(TouchId.promptCount == promptsAfterStart + 2)

        permissionSession.beginToolCall()
        precondition(permissionSession.authorizeRemoteMutation(
            account: "connection-ssh",
            scope: .sshEdit,
            reason: "test",
            at: permissionStart.addingTimeInterval(899)))
        precondition(TouchId.promptCount == promptsAfterStart + 2)
        precondition(permissionSession.statsDescription().contains("Huella omitida por sesión permisible"))

        permissionSession.beginToolCall()
        precondition(permissionSession.authorizeRemoteMutation(
            account: "connection-db",
            scope: .databaseEdit,
            reason: "test",
            at: permissionStart.addingTimeInterval(899)))
        precondition(permissionSession.statsDescription().contains("database_edit"))

        permissionSession.beginToolCall()
        precondition(permissionSession.authorizeRemoteMutation(
            account: "connection-ssh",
            scope: .sshEdit,
            reason: "test",
            at: permissionStart.addingTimeInterval(900)))
        precondition(TouchId.promptCount == promptsAfterStart + 3)
        precondition(permissionSession.statsDescription().contains("La sesión permisible venció"))

        let durationGrant = PermissiveSessionGrant(
            account: "connection-ssh",
            connectionName: "Servidor de prueba",
            scope: .sshEdit)
        let invalidDurationSession = AuthSession()
        let promptsBeforeInvalidDurations = TouchId.promptCount
        for duration in [0, 61] {
            precondition(!invalidDurationSession.startPermissiveSession(
                grants: [durationGrant],
                durationMinutes: duration,
                reason: "test",
                at: permissionStart))
        }
        precondition(TouchId.promptCount == promptsBeforeInvalidDurations)

        let extendedSession = AuthSession()
        let extendedStart = Date(timeIntervalSince1970: 3_000)
        precondition(extendedSession.startPermissiveSession(
            grants: [durationGrant],
            durationMinutes: AuthSession.maximumPermissiveSessionDurationMinutes,
            reason: "test",
            at: extendedStart))
        let promptsAfterExtendedStart = TouchId.promptCount
        precondition(extendedSession.authorizeRemoteMutation(
            account: "connection-ssh",
            scope: .sshEdit,
            reason: "test",
            at: extendedStart.addingTimeInterval(3_599)))
        precondition(TouchId.promptCount == promptsAfterExtendedStart)
        extendedSession.beginToolCall()
        precondition(extendedSession.authorizeRemoteMutation(
            account: "connection-ssh",
            scope: .sshEdit,
            reason: "test",
            at: extendedStart.addingTimeInterval(3_600)))
        precondition(TouchId.promptCount == promptsAfterExtendedStart + 1)
        precondition(extendedSession.statsDescription().contains("La sesión permisible venció"))
        print("AuthSession authorization tests passed")
    }
}
