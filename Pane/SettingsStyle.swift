// System Settings-style building blocks for the Fingerprint & Password pane.
// From HuaweiSMCGUI (same author), where this layout is proven in System Settings on Tahoe.
//
// System Settings shows a third-party pane at the size the pane reports when
// it loads, and scrolls it as a whole. SwiftUI's grouped Form scrolls by
// itself and has no fixed height, so the page is built from these pieces
// instead: rounded groups with rows, hairline dividers, section headers and
// footers, matching the layout of Apple's own settings pages in light and
// dark mode. Their height is exact, so the pane can report it.

import SwiftUI
import AppKit

enum SettingsMetrics {
    static let paneWidth: CGFloat = 660       // what System Settings shows of a pane
    static let pageInset: CGFloat = 40        // margin around the groups (narrower groups, centered)
    static let pageTopInset: CGFloat = 20     // less above the first group, as on Apple's pages
    static let groupSpacing: CGFloat = 22
    static let rowInsetH: CGFloat = 10
    static let rowInsetV: CGFloat = 9
    static let rowMinHeight: CGFloat = 40
    static let corner: CGFloat = 12
}

extension Color {
    /// Group background, like System Settings' grouped rows: on Tahoe the pane itself is white in
    /// light mode and the groups a light gray on it (247 on 255, measured from Apple's Keyboard
    /// pane), and a slightly lifted surface in dark mode. (0.1.8: light mode was a white card,
    /// which vanished on Tahoe's white background.)
    static let settingsGroup = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.05)
            : NSColor(white: 0, alpha: 0.031)
    })
    static let settingsGroupBorder = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.07)
            : NSColor(white: 0, alpha: 0.04)
    })
    static let settingsSeparator = Color(nsColor: .separatorColor)
}

/// A rounded group of rows, with an optional header above and footer below.
struct SettingsGroup<Content: View>: View {
    var header: String? = nil
    var footer: String? = nil
    /// A second footer paragraph that always takes its space and is only drawn when `showNote`:
    /// System Settings sizes the page once, so the page height mustn't change after loading.
    var note: String? = nil
    var showNote: Bool = true
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let header {
                Text(header)
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.leading, SettingsMetrics.rowInsetH)
            }
            VStack(spacing: 0) { content }
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: SettingsMetrics.corner, style: .continuous)
                        .fill(Color.settingsGroup)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: SettingsMetrics.corner, style: .continuous)
                        .strokeBorder(Color.settingsGroupBorder, lineWidth: 0.5)
                )
            if let footer, !footer.isEmpty {
                Text(footer)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SettingsMetrics.rowInsetH)
            }
            if let note, !note.isEmpty {
                Text(note)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SettingsMetrics.rowInsetH)
                    .padding(.top, 6)
                    .opacity(showNote ? 1 : 0)
                    .accessibilityHidden(!showNote)
            }
        }
    }
}

/// One row: title (and optional subtitle) on the left, a value or control on the right.
struct SettingsRow<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, SettingsMetrics.rowInsetH)
        .padding(.vertical, SettingsMetrics.rowInsetV)
        .frame(minHeight: SettingsMetrics.rowMinHeight)
    }
}

extension SettingsRow where Trailing == Text {
    /// A row with a plain secondary value, like most rows in System Settings.
    init(_ title: String, value: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = Text(value).foregroundColor(.secondary)
    }
}

/// Hairline between rows of a group, inset like Apple's.
struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.settingsSeparator)
            .frame(height: 0.5)
            .padding(.horizontal, SettingsMetrics.rowInsetH)
    }
}
