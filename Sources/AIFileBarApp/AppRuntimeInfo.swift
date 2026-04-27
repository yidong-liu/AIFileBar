import Foundation

enum AppRuntimeInfo {
    static let currentVersion = "0.2.0"
    static let currentBuild = "2"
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
