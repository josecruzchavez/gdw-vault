import Foundation

final class OpenSSHConfigImporter {
    private let store: Store

    init(store: Store = .shared) {
        self.store = store
    }

    func importFile(at path: String) throws -> ConnectionImportSummary {
        let contents = try String(contentsOfFile: path, encoding: .utf8)
        let parsed = Self.parse(contents: contents)
        guard !parsed.records.isEmpty || parsed.skipped > 0 else {
            throw NSError(domain: "GDWVault", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "No se encontraron bloques Host explícitos en el archivo OpenSSH."
            ])
        }
        return ConnectionImportSupport.importRecords(parsed.records, skipped: parsed.skipped, store: store)
    }

    static func parse(contents: String) -> (records: [ConnectionImportRecord], skipped: Int) {
        var globalValues: [String: String] = [:]
        var valuesByAlias: [String: [String: String]] = [:]
        var skipped = 0
        var currentAliases: [String] = []
        var currentValues: [String: String] = [:]
        var inMatchBlock = false
        var hasStartedHostBlock = false

        func saveCurrentBlock() {
            guard !inMatchBlock else { return }
            for alias in currentAliases {
                var resolved = globalValues
                for (key, value) in currentValues where resolved[key] == nil {
                    resolved[key] = value
                }
                var previous = valuesByAlias[alias] ?? [:]
                for (key, value) in resolved where previous[key] == nil {
                    previous[key] = value
                }
                valuesByAlias[alias] = previous
            }
        }

        for line in contents.components(separatedBy: .newlines) {
            let fields = tokenize(line)
            guard let directive = fields.first?.lowercased() else { continue }
            let values = Array(fields.dropFirst())

            if directive == "host" {
                saveCurrentBlock()
                inMatchBlock = false
                hasStartedHostBlock = true
                currentValues = [:]
                currentAliases = values.filter {
                    !$0.isEmpty && !$0.contains("*") && !$0.contains("?") && !$0.hasPrefix("!")
                }
                continue
            }
            if directive == "match" {
                saveCurrentBlock()
                inMatchBlock = true
                currentAliases = []
                currentValues = [:]
                continue
            }
            guard !values.isEmpty else { continue }

            let value = values.joined(separator: " ")
            if !hasStartedHostBlock && !inMatchBlock {
                globalValues[directive] = globalValues[directive] ?? value
            } else if !inMatchBlock && !currentAliases.isEmpty {
                currentValues[directive] = currentValues[directive] ?? value
            }
        }
        saveCurrentBlock()

        let records = valuesByAlias.compactMap { alias, values -> ConnectionImportRecord? in
            let configuredHost = values["hostname"]
            let host = configuredHost == "%h" ? alias : (configuredHost ?? alias)
            guard !host.isEmpty else {
                skipped += 1
                return nil
            }
            let port = values["port"].flatMap(Int.init).flatMap { (1...65535).contains($0) ? $0 : nil }
            let identity = values["identityfile"].flatMap {
                $0.contains("%") || $0.contains("*") || $0.contains("?") ? nil : $0
            }
            return ConnectionImportRecord(
                groupName: "OpenSSH",
                name: alias,
                host: host,
                port: port,
                protocolType: "ssh",
                username: values["user"],
                identityFile: identity,
                notes: nil
            )
        }.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        return (records, skipped)
    }

    private static func tokenize(_ line: String) -> [String] {
        var result: [String] = []
        var token = ""
        var quote: Character?
        var escaped = false

        for character in line {
            if escaped {
                token.append(character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if let activeQuote = quote {
                if character == activeQuote {
                    quote = nil
                } else {
                    token.append(character)
                }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character == "#" {
                break
            } else if character.isWhitespace {
                if !token.isEmpty {
                    result.append(token)
                    token = ""
                }
            } else {
                token.append(character)
            }
        }
        if escaped { token.append("\\") }
        if !token.isEmpty { result.append(token) }
        return result
    }
}
