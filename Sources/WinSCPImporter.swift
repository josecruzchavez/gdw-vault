import Foundation

final class WinSCPImporter {
    private let store: Store

    init(store: Store = .shared) {
        self.store = store
    }

    func importFile(at path: String) throws -> ConnectionImportSummary {
        let contents = try String(contentsOfFile: path, encoding: .utf8)
        let parsed = Self.parse(contents: contents)
        guard !parsed.records.isEmpty || parsed.skipped > 0 else {
            throw NSError(domain: "GDWVault", code: 4, userInfo: [
                NSLocalizedDescriptionKey: "No se encontraron sesiones WinSCP en el archivo INI."
            ])
        }
        return ConnectionImportSupport.importRecords(parsed.records, skipped: parsed.skipped, store: store)
    }

    static func parse(contents: String) -> (records: [ConnectionImportRecord], skipped: Int) {
        var records: [ConnectionImportRecord] = []
        var skipped = 0
        var sectionPath: [String]?
        var properties: [String: String] = [:]

        func saveSection() {
            guard let sectionPath else { return }
            guard let host = properties["hostname"], !host.isEmpty,
                  let protocolNumber = properties["fsprotocol"],
                  let protocolType = protocolName(protocolNumber, encryption: properties["ftpencryption"]) else {
                if !sectionPath.isEmpty && sectionPath.last?.lowercased() != "default settings" {
                    skipped += 1
                }
                return
            }
            guard let name = sectionPath.last, !name.isEmpty,
                  name.lowercased() != "default settings" else { return }

            let parent = sectionPath.dropLast().joined(separator: " / ")
            let groupName = parent.isEmpty ? "WinSCP" : "WinSCP / \(parent)"
            let port = properties["portnumber"].flatMap(Int.init).flatMap {
                (1...65535).contains($0) ? $0 : nil
            }
            let keyFile = properties["publickeyfile"].flatMap(cleanValue)
            let isWindowsPath = keyFile.map {
                $0.range(of: #"^[A-Za-z]:[\\/]"#, options: .regularExpression) != nil || $0.hasPrefix("\\\\")
            } ?? false
            let notes: String?
            if isWindowsPath {
                notes = "Ruta de llave exportada desde Windows; selecciona una ruta local en esta Mac."
            } else if keyFile?.lowercased().hasSuffix(".ppk") == true {
                notes = "La llave PuTTY (.ppk) puede requerir conversión a formato OpenSSH."
            } else {
                notes = nil
            }
            records.append(ConnectionImportRecord(
                groupName: groupName,
                name: name,
                host: host,
                port: port,
                protocolType: protocolType,
                username: properties["username"].flatMap(cleanValue),
                identityFile: isWindowsPath ? nil : keyFile,
                notes: notes
            ))
        }

        for rawLine in contents.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("["),
               let closing = line.lastIndex(of: "]"),
               closing > line.startIndex {
                saveSection()
                let section = String(line[line.index(after: line.startIndex)..<closing])
                let parts = section.split(separator: "\\", omittingEmptySubsequences: true)
                    .map { String($0).removingPercentEncoding ?? String($0) }
                if parts.count >= 2, parts[0].lowercased() == "sessions" {
                    sectionPath = Array(parts.dropFirst())
                } else {
                    sectionPath = nil
                }
                properties = [:]
                continue
            }

            guard sectionPath != nil, !line.isEmpty, !line.hasPrefix(";"),
                  let equals = line.firstIndex(of: "=") else { continue }
            let key = line[..<equals].trimmingCharacters(in: .whitespaces).lowercased()
            let value = String(line[line.index(after: equals)...]).trimmingCharacters(in: .whitespaces)
            properties[key] = value
        }
        saveSection()
        return (records, skipped)
    }

    private static func protocolName(_ raw: String, encryption: String?) -> String? {
        switch raw {
        case "0": return "sftp"
        case "1": return "ssh"
        case "2":
            switch encryption {
            case "1": return "ftpes"
            case "2": return "ftps"
            default: return "ftp"
            }
        default: return nil
        }
    }

    private static func cleanValue(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
        return value.isEmpty ? nil : value
    }
}
