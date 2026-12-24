import SwiftUI
import UIKit

enum AppTheme {
    static let accent = adaptive(light: UIColor(red: 0.15, green: 0.35, blue: 0.30, alpha: 1),
                                 dark: UIColor(red: 0.57, green: 0.79, blue: 0.66, alpha: 1))
    static let ink = Color.primary
    static let muted = Color.secondary
    static let canvas = adaptive(light: UIColor(red: 0.97, green: 0.96, blue: 0.93, alpha: 1),
                                 dark: UIColor(red: 0.075, green: 0.09, blue: 0.08, alpha: 1))
    static let sage = adaptive(light: UIColor(red: 0.88, green: 0.93, blue: 0.87, alpha: 1),
                               dark: UIColor(red: 0.16, green: 0.25, blue: 0.20, alpha: 1))
    static let peach = adaptive(light: UIColor(red: 0.98, green: 0.89, blue: 0.82, alpha: 1),
                                dark: UIColor(red: 0.33, green: 0.23, blue: 0.18, alpha: 1))

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

struct AppCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(AppTheme.accent.opacity(0.07), lineWidth: 1)
            }
    }
}

struct SectionHeading: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.title3.weight(.semibold))
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(AppTheme.accent)
                .padding(18)
                .background(AppTheme.sage, in: Circle())
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}
