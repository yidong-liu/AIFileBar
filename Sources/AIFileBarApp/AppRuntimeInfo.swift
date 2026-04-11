import Foundation

enum AppRuntimeInfo {
    static let currentVersion = "0.1.0"
    static let currentBuild = "1"
    static let repositoryOwner = "yidong-liu"
    static let repositoryName = "AIFileBar"

    static var displayVersion: String {
        "v\(currentVersion) (build \(currentBuild))"
    }

    static var latestReleaseAPIURL: URL {
        URL(string: "https://api.github.com/repos/\(repositoryOwner)/\(repositoryName)/releases/latest")!
    }

    static var releasesPageURL: URL {
        URL(string: "https://github.com/\(repositoryOwner)/\(repositoryName)/releases")!
    }
}
