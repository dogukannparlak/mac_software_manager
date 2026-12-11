import SwiftUI

/// Compact per-source scan status strip shown at the top of `UpdatesView`:
/// each update source displays its own cache age or failure badge.
struct SourceStatusStrip: View {
    @Environment(LocalizationStore.self) private var loc

    let statuses: [SourceScanStatus]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(statuses) { status in
                    HStack(spacing: 5) {
                        Image(systemName: status.failed ? "exclamationmark.triangle.fill" : status.source.symbol)
                            .font(.caption2)
                            .foregroundStyle(status.failed ? .orange : .secondary)
                        Text(status.source.label[loc.language])
                            .font(.caption.weight(.medium))
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        Text(sourceAgeText(for: status))
                            .font(.caption)
                            .foregroundStyle(status.failed ? .orange : .secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(
                            status.failed
                                ? Color.orange.opacity(0.12)
                                : Color(nsColor: .controlBackgroundColor)
                        )
                    )
                    .help(status.errorDetail ?? sourceAgeText(for: status))
                }
            }
        }
    }

    private func sourceAgeText(for status: SourceScanStatus) -> String {
        if status.failed {
            if let last = status.lastChecked {
                let relative = AppFormatters.relativeDate(last, language: loc.language)
                return "\(UIStrings.scanFailedShort[loc.language]) (\(relative))"
            }
            return UIStrings.scanFailedShort[loc.language]
        }
        guard let last = status.lastChecked else {
            return UIStrings.scanNeverShort[loc.language]
        }
        return AppFormatters.relativeDate(last, language: loc.language)
    }
}
