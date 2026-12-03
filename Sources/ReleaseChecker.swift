import Foundation

final class ReleaseChecker {
    struct Update {
        let version: String
        let url: URL
    }

    enum CheckError: LocalizedError {
        case requestFailed
        case httpStatus(Int)
        case invalidRelease

        var errorDescription: String? {
            switch self {
            case .requestFailed:
                return "No se pudo conectar con GitHub. Revisa la conexión e inténtalo de nuevo."
            case .httpStatus(let status):
                return "GitHub respondió con el estado HTTP \(status). Inténtalo de nuevo más tarde."
            case .invalidRelease:
                return "GitHub devolvió información de versión no válida."
            }
        }
    }

    private struct LatestRelease: Decodable {
        let tagName: String
        let htmlUrl: String

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlUrl = "html_url"
        }
    }

    static let shared = ReleaseChecker()
    static let checkInterval: TimeInterval = 72 * 60 * 60

    private let defaults = UserDefaults.standard
    private let session: URLSession
    private let lastCheckKey = "releaseChecker.lastCheck"
    private let cachedVersionKey = "releaseChecker.version"
    private let cachedURLKey = "releaseChecker.url"
    private var timer: Timer?
    private var isChecking = false
    private var pendingCompletions: [(Result<Update?, CheckError>) -> Void] = []
    private var onAvailabilityChange: ((Update?) -> Void)?

    private(set) var availableUpdate: Update?

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        session = URLSession(configuration: configuration)
        availableUpdate = Self.readCachedUpdate(
            defaults: defaults,
            currentVersion: Self.installedVersion)
    }

    func start(onAvailabilityChange: @escaping (Update?) -> Void) {
        self.onAvailabilityChange = onAvailabilityChange
        if timer == nil {
            timer = Timer.scheduledTimer(
                withTimeInterval: Self.checkInterval,
                repeats: true
            ) { [weak self] _ in
                self?.checkIfDue()
            }
            timer?.tolerance = 60 * 60
        }
        checkIfDue()
    }

    func checkIfDue() {
        check(force: false, completion: nil)
    }

    func checkNow(completion: @escaping (Result<Update?, CheckError>) -> Void) {
        check(force: true, completion: completion)
    }

    static func isNewer(_ candidate: String, than installed: String) -> Bool {
        guard let candidateVersion = numericVersion(candidate),
              let installedVersion = numericVersion(installed) else {
            return false
        }
        for (candidatePart, installedPart) in zip(candidateVersion, installedVersion) {
            if candidatePart != installedPart {
                return candidatePart > installedPart
            }
        }
        return false
    }

    private static var installedVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "0.0.0"
    }

    private static func numericVersion(_ value: String) -> [Int]? {
        let withoutPrefix = value.hasPrefix("v") ? String(value.dropFirst()) : value
        let components = withoutPrefix.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count == 3 else { return nil }
        var numbers: [Int] = []
        for component in components {
            guard !component.isEmpty,
                  component.allSatisfy(\.isNumber),
                  let number = Int(component) else {
                return nil
            }
            numbers.append(number)
        }
        return numbers
    }

    private static func readCachedUpdate(
        defaults: UserDefaults,
        currentVersion: String
    ) -> Update? {
        guard let version = defaults.string(forKey: "releaseChecker.version"),
              isNewer(version, than: currentVersion),
              let address = defaults.string(forKey: "releaseChecker.url"),
              let url = URL(string: address),
              isTrustedReleaseURL(url) else {
            return nil
        }
        return Update(version: version, url: url)
    }

    private static func isTrustedReleaseURL(_ url: URL) -> Bool {
        url.scheme == "https"
            && url.host == "github.com"
            && url.path.hasPrefix("/josecruzchavez/gdw-vault/releases/")
    }

    private func check(
        force: Bool,
        completion: ((Result<Update?, CheckError>) -> Void)?
    ) {
        if isChecking {
            if let completion {
                pendingCompletions.append(completion)
            }
            return
        }

        if !force,
           let lastCheck = defaults.object(forKey: lastCheckKey) as? Date,
           Date().timeIntervalSince(lastCheck) < Self.checkInterval {
            onAvailabilityChange?(availableUpdate)
            completion?(.success(availableUpdate))
            return
        }

        isChecking = true
        if let completion {
            pendingCompletions.append(completion)
        }
        defaults.set(Date(), forKey: lastCheckKey)

        var request = URLRequest(
            url: URL(string: "https://api.github.com/repos/josecruzchavez/gdw-vault/releases/latest")!,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("GDW Vault", forHTTPHeaderField: "User-Agent")

        session.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if error != nil {
                    self.finish(.failure(.requestFailed))
                    return
                }
                guard let response = response as? HTTPURLResponse else {
                    self.finish(.failure(.requestFailed))
                    return
                }
                guard response.statusCode == 200 else {
                    self.finish(.failure(.httpStatus(response.statusCode)))
                    return
                }
                guard let data,
                      let release = try? JSONDecoder().decode(LatestRelease.self, from: data),
                      let url = URL(string: release.htmlUrl),
                      Self.isTrustedReleaseURL(url) else {
                    self.finish(.failure(.invalidRelease))
                    return
                }
                let update = Self.isNewer(release.tagName, than: Self.installedVersion)
                    ? Update(version: release.tagName, url: url)
                    : nil
                self.finish(.success(update))
            }
        }.resume()
    }

    private func finish(_ result: Result<Update?, CheckError>) {
        isChecking = false
        if case .success(let update) = result {
            availableUpdate = update
            if let update {
                defaults.set(update.version, forKey: cachedVersionKey)
                defaults.set(update.url.absoluteString, forKey: cachedURLKey)
            } else {
                defaults.removeObject(forKey: cachedVersionKey)
                defaults.removeObject(forKey: cachedURLKey)
            }
            onAvailabilityChange?(update)
        } else if case .failure(let error) = result {
            DiagnosticLogger.record("release_check_failed", error.localizedDescription)
        }

        let completions = pendingCompletions
        pendingCompletions.removeAll()
        completions.forEach { $0(result) }
    }
}
