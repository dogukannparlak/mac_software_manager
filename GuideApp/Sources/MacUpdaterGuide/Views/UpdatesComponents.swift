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

/// Queue pause/resume bar shown while items or tools are waiting in queue.
struct QueueControlCard: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit

    var body: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: toolkit.isQueuePaused ? "pause.circle.fill" : "clock.fill")
                    .font(.title3)
                    .foregroundStyle(toolkit.isQueuePaused ? .orange : .secondary)
                Text(
                    String(
                        format: (toolkit.isQueuePaused
                            ? UIStrings.queuePausedFormat
                            : UIStrings.queueWaitingFormat)[loc.language],
                        toolkit.totalQueuedCount
                    )
                )
                .font(.callout.weight(.medium))
                Spacer(minLength: 8)
                if toolkit.isQueuePaused {
                    Button(UIStrings.resumeQueue[loc.language]) {
                        toolkit.resumeQueue()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                } else {
                    Button(UIStrings.pauseQueue[loc.language]) {
                        toolkit.pauseQueue()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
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

/// Pre-run summary of what a batch update (selected items or "Update Everything")
/// will do, what will be skipped, and whether any package may ask for sudo.
struct UpdateExecutionPlan: Identifiable, Equatable, Sendable {
    let id = UUID()
    let updatableItems: [UpdateItem]
    let skippedItems: [UpdateItem]
    let updatableOtherPackages: [OtherPackage]
    let isBulkRun: Bool

    var totalToUpdate: Int { updatableItems.count + updatableOtherPackages.count }
    var mayRequirePrivilege: Bool { updatableItems.contains { $0.source == .cask } }

    static func build(
        items: [UpdateItem],
        otherPackages: [OtherPackage] = [],
        isBulkRun: Bool = false
    ) -> UpdateExecutionPlan {
        UpdateExecutionPlan(
            updatableItems: items.filter(\.canUpdateInApp),
            skippedItems: items.filter { !$0.canUpdateInApp },
            updatableOtherPackages: otherPackages.filter(\.isUpdatable),
            isBulkRun: isBulkRun
        )
    }
}

/// Pre-run preview sheet showing sources, version transitions, skipped items,
/// and potential privilege/Terminal requirements before starting updates.
struct UpdatePreviewSheet: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(\.dismiss) private var dismiss

    let plan: UpdateExecutionPlan
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "checklist")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text(UIStrings.previewTitle[loc.language])
                    .font(.headline)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if plan.totalToUpdate > 0 {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(String(format: UIStrings.previewWillUpdateFormat[loc.language], plan.totalToUpdate))
                                .font(.subheadline.weight(.semibold))

                            ForEach(plan.updatableItems) { item in
                                HStack(spacing: 8) {
                                    Image(systemName: item.source.symbol)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 16)
                                    Text(item.name)
                                        .font(.callout.weight(.medium))
                                    Spacer(minLength: 8)
                                    Text("\(item.currentVersion) → \(item.newVersion)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }

                            ForEach(plan.updatableOtherPackages) { pkg in
                                HStack(spacing: 8) {
                                    Image(systemName: pkg.source.symbol)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 16)
                                    Text(pkg.name)
                                        .font(.callout.weight(.medium))
                                    Spacer(minLength: 8)
                                    Text("\(pkg.version) → \(pkg.latestVersion ?? "?")")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }

                    if !plan.skippedItems.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(String(format: UIStrings.previewSkippedFormat[loc.language], plan.skippedItems.count))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)

                            ForEach(plan.skippedItems) { item in
                                HStack(spacing: 8) {
                                    Image(systemName: item.source.symbol)
                                        .foregroundStyle(.tertiary)
                                        .frame(width: 16)
                                    Text(item.name)
                                        .font(.callout)
                                        .foregroundStyle(.secondary)
                                    Spacer(minLength: 8)
                                    Text("\(item.currentVersion) → \(item.newVersion)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 280)

            if plan.mayRequirePrivilege {
                Label(UIStrings.previewSudoNote[loc.language], systemImage: "lock.shield")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer(minLength: 0)
                Button(UIStrings.cancel[loc.language], role: .cancel) {
                    dismiss()
                }
                Button(String(format: UIStrings.previewStartFormat[loc.language], plan.totalToUpdate)) {
                    dismiss()
                    onConfirm()
                }
                .buttonStyle(.borderedProminent)
                .disabled(plan.totalToUpdate == 0)
            }
        }
        .padding(22)
        .frame(width: 520)
    }
}
