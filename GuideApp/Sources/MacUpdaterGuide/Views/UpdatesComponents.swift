import AppKit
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

/// Interactive repair sheet when a Homebrew cask upgrade fails because an
/// unmanaged `.app` bundle already occupies the destination path.
struct CaskConflictSheet: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit
    @Environment(\.dismiss) private var dismiss

    let conflict: ToolkitController.CaskConflict

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                Text(UIStrings.conflictSheetTitle[loc.language])
                    .font(.headline)
            }

            Text(String(format: UIStrings.conflictSheetMessageFormat[loc.language], conflict.item.name))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

            Text(conflict.appPath)
                .font(.callout.monospaced())
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
                .textSelection(.enabled)

            Text(UIStrings.conflictBackupHelp[loc.language])
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button(UIStrings.showInFinder[loc.language]) {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: conflict.appPath)])
                }
                .buttonStyle(.bordered)

                Button(UIStrings.ignoreThis[loc.language]) {
                    toolkit.ignore(type: "cask", id: conflict.item.name, name: conflict.item.name)
                    dismiss()
                }
                .buttonStyle(.bordered)

                Spacer(minLength: 8)

                Button(UIStrings.cancel[loc.language], role: .cancel) {
                    dismiss()
                }

                Button(UIStrings.conflictBackupAndReinstall[loc.language]) {
                    toolkit.repairCaskConflict(conflict)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 520)
    }
}
