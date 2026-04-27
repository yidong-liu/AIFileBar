import AppKit
import SwiftUI

enum AppThemeColors {
    static let windowGradientTop = Color(nsColor: .windowBackgroundColor)
    static let windowGradientBottom = Color(nsColor: .underPageBackgroundColor)
    static let panel = Color(nsColor: .controlBackgroundColor)
    static let sidebar = Color(nsColor: .controlBackgroundColor)
    static let elevated = Color(nsColor: .textBackgroundColor)
    static let panelStroke = Color(nsColor: .separatorColor)
    static let softFill = Color(nsColor: .quaternaryLabelColor).opacity(0.18)
    static let accentFill = Color.accentColor.opacity(0.18)
    static let badgeFill = Color.accentColor
    static let dangerFill = Color.red.opacity(0.16)
    static let subduedFill = Color.primary.opacity(0.05)
    static let codeBackground = Color(nsColor: .textBackgroundColor)
    static let popoverBackground = Color(nsColor: .windowBackgroundColor)
    static let tintText = Color.accentColor
    static let folderTint = Color(nsColor: .systemYellow)
    static let timelineNode = Color.accentColor
    static let timelineLine = Color(nsColor: .separatorColor).opacity(0.72)
    static let timelineModifiedFill = Color.accentColor.opacity(0.16)
}
