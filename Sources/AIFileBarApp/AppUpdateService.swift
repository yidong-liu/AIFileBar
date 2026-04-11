import Foundation

struct AppReleaseInfo: Decodable {
    let tagName: String
    let htmlURL: URL
    let name: String?
    let publishedAt: Date?

    private enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case name
        case publishedAt = "published_at"
    }

    var normalizedVersion: String {
        Self.normalizeVersion(tagName)
    }

    var displayName: String {
        let trimmedName = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedName.isEmpty ? tagName : trimmedName
    }

    static func normalizeVersion(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("v") {
            return String(trimmed.dropFirst())
        }
        return trimmed
    }
}

enum AppUpdateService {
    static func fetchLatestRelease() async throws -> AppReleaseInfo {
        var request = URLRequest(url: AppRuntimeInfo.latestReleaseAPIURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("AIFileBar/\(AppRuntimeInfo.currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AppUpdateError.invalidResponse
        }
        guard (200 ... 299).contains(httpResponse.statusCode) else {
            throw AppUpdateError.httpStatus(httpResponse.statusCode)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppReleaseInfo.self, from: data)
    }

    static func isRemoteVersionNewer(remote: String, local: String) -> Bool {
        let remoteParts = parseVersion(remote)
        let localParts = parseVersion(local)
        let count = max(remoteParts.count, localParts.count)

        for index in 0..<count {
            let remoteValue = index < remoteParts.count ? remoteParts[index] : 0
            let localValue = index < localParts.count ? localParts[index] : 0
            if remoteValue != localValue {
                return remoteValue > localValue
            }
        }

        return false
    }

    private static func parseVersion(_ version: String) -> [Int] {
        AppReleaseInfo.normalizeVersion(version)
            .split(separator: ".")
            .map { component in
                Int(component.prefix { $0.isNumber }) ?? 0
            }
    }
}

enum AppUpdateError: LocalizedError {
    case invalidResponse
    case httpStatus(Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "更新接口返回了无法识别的响应。"
        case let .httpStatus(statusCode):
            return "更新接口返回了 HTTP \(statusCode)。"
        }
    }
}
