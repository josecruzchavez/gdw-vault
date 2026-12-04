import Foundation

struct ConnectionImportSummary {
    var groups = 0
    var connections = 0
    var skipped = 0
    var errors: [String] = []
}

struct ConnectionImportRecord {
    let groupName: String
    let name: String
    let host: String
    let port: Int?
    let protocolType: String
    let username: String?
    let identityFile: String?
    let notes: String?
}

enum ConnectionImportSupport {
    static func importRecords(_ records: [ConnectionImportRecord], skipped: Int = 0,
                              store: Store = .shared) -> ConnectionImportSummary {
        var summary = ConnectionImportSummary(skipped: skipped)
        var importedGroups = Set<String>()
        var keys = store.listKeys()

        for record in records {
            let groupId = store.upsertGroup(record.groupName)
            importedGroups.insert(record.groupName)

            var details: [String: String]?
            var keyId: Int?
            if let identityFile = record.identityFile, !identityFile.isEmpty, identityFile != "none" {
                let path = (identityFile as NSString).expandingTildeInPath
                if let existingKey = keys.first(where: {
                    guard let existingPath = $0["secret_path"] as? String else { return false }
                    return normalizedPath(existingPath) == normalizedPath(path)
                }), let id = existingKey["id"] as? Int {
                    keyId = id
                } else {
                    let baseName = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                    let keyName = uniqueKeyName(baseName.isEmpty ? record.name : baseName, in: keys)
                    let id = store.upsertKey(name: keyName, pubPath: nil, secretPath: path, notes: nil)
                    guard id > 0 else {
                        summary.skipped += 1
                        continue
                    }
                    keyId = id
                    keys = store.listKeys()
                }
                if keyId != nil { details = ["auth": "key"] }
            }

            let connectionId = store.upsertConnection(
                groupId: groupId,
                name: record.name,
                host: record.host,
                port: record.port,
                protocolType: record.protocolType,
                username: record.username,
                secret: nil,
                notes: record.notes,
                details: details,
                keyId: keyId
            )
            if connectionId > 0 {
                summary.connections += 1
            } else {
                summary.skipped += 1
            }
        }

        summary.groups = importedGroups.count
        return summary
    }

    private static func normalizedPath(_ path: String) -> String {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
            .standardizedFileURL.path
    }

    private static func uniqueKeyName(_ baseName: String, in keys: [[String: Any]]) -> String {
        let names = Set(keys.compactMap { $0["name"] as? String }.map { $0.lowercased() })
        guard names.contains(baseName.lowercased()) else { return baseName }
        var suffix = 2
        while names.contains("\(baseName) (\(suffix))".lowercased()) {
            suffix += 1
        }
        return "\(baseName) (\(suffix))"
    }
}
