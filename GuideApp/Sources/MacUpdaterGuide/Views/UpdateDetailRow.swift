import SwiftUI

struct UpdateDetailRow: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit
    @Environment(AppIconCache.self) private var icons
    @Environment(\.openURL) private var openURL

    let item: UpdateItem
    var isSelected = false
    var onToggleSelection: (() -> Void)?

    /// Up while this row's own cancel button is waiting on its confirmation -
    /// separate from the page-level one, which cancels the bulk run.
    @State private var showCancelConfirmation = false

    /// This row's own outcome, independent of whatever else the toolkit is
    /// doing - set only by pressing this row's own Update button, never by a
    /// bulk "Update Everything" run passing through this package.
    private var rowStatus: ToolkitController.ItemUpdateStatus? {
        toolkit.itemStatuses[item.id]
    }

    /// Why this row's own update failed - stderr from that run, kept for as
    /// long as the failed badge is up (`ToolkitController.itemFailureReasons`).
    private var failureReason: String? {
        toolkit.itemFailureReasons[item.id]?.text(for: loc.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                if let onToggleSelection, canUpdateHere {
                    Button(action: onToggleSelection) {
                        Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                            .font(.title3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(UIStrings.selectForUpdate[loc.language]))
                }

                iconView

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.body.weight(.medium))

                    HStack(spacing: 6) {
                        Text(item.currentVersion)
                            .foregroundStyle(.secondary)
                        Image(systemName: "arrow.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Text(item.newVersion)
                            .foregroundStyle(.primary)
                    }
                    .font(.callout.monospacedDigit())
                }

                Spacer(minLength: 8)

                if let link = item.link {
                    Button {
                        openURL(link)
                    } label: {
                        Image(systemName: "arrow.up.right.square")
                    }
                    .buttonStyle(.borderless)
                    .help(link.absoluteString)
                    .accessibilityLabel(Text(UIStrings.openInBrowser[loc.language]))
                }

                // Per-item actions, back from the old menu but somewhere they fit
                if canUpdateHere {
                    updateControl
                }

                Menu {
                    if canUpdateHere {
                        if rowStatus == .failed {
                            Button(UIStrings.retryUpdate[loc.language]) {
                                toolkit.retryItem(item)
                            }
                            .disabled(blocksNewLaunch)
                        } else {
                            Button(UIStrings.updateThis[loc.language]) {
                                toolkit.updateSingle(item)
                            }
                            .disabled(blocksNewLaunch || rowStatus != nil)
                        }
                    }
                    if item.source == .sparkle {
                        Button(UIStrings.dryRun[loc.language]) {
                            toolkit.installApp(named: item.name, dryRun: true)
                        }
                    }
                    if let ignoreType {
                        Divider()
                        Button(String(format: UIStrings.snoozeThisVersionFormat[loc.language], item.newVersion)) {
                            toolkit.snoozeVersion(for: item)
                        }
                        Button(UIStrings.ignoreThis[loc.language]) {
                            toolkit.ignore(type: ignoreType, id: ignoreIdentifier, name: item.name)
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(Text(UIStrings.moreOptions[loc.language]))
            }

            // Directly under this row, not the whole page - the App Store way
            // of showing "this one is the one currently installing". A
            // determinate fill with a percentage, not the bouncing
            // indeterminate animation - real for a cask's own download when
            // the shell watcher has one to report, simulated otherwise; see
            // `itemFractions`.
            if rowStatus == .updating, let fraction = toolkit.itemFractions[item.id] {
                HStack(spacing: 8) {
                    ProgressView(value: fraction)
                        .progressViewStyle(.linear)
                    Text(fraction, format: .percent.precision(.fractionLength(0)))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }
                .padding(.leading, 42)
            }

            // What went wrong, under the row it went wrong on. The badge
            // above only says "failed"; this is the sentence brew or mas
            // actually printed, which used to be thrown away with the
            // process outcome it arrived in.
            if rowStatus == .failed, let failureReason {
                Text(failureReason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 42)
            }
        }
        .padding(.vertical, 6)
        .confirmationDialog(
            UIStrings.cancelUpdateConfirmTitle[loc.language],
            isPresented: $showCancelConfirmation,
            titleVisibility: .visible
        ) {
            Button(UIStrings.cancelUpdateConfirmAction[loc.language], role: .destructive) {
                toolkit.cancelItemUpdate(item.id)
            }
            Button(UIStrings.cancelUpdateKeepGoing[loc.language], role: .cancel) { }
        } message: {
            Text(UIStrings.cancelUpdateConfirmMessage[loc.language])
        }
    }

    /// Update button while idle; a spinner while this row's own run is in
    /// flight; a transient "Updated" / "Update failed" once it lands.
    @ViewBuilder
    private var updateControl: some View {
        switch rowStatus {
        case .queued:
            HStack(spacing: 6) {
                Label(UIStrings.queuedRowStatus[loc.language], systemImage: "clock")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
                cancelRowButton
            }
        case .updating:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                    .frame(minWidth: 60)
                cancelRowButton
            }
        case .succeeded:
            Label(UIStrings.updatedRowStatus[loc.language], systemImage: "checkmark.circle.fill")
                .font(.callout.weight(.medium))
                .foregroundStyle(.green)
        case .failed:
            HStack(spacing: 8) {
                Label(UIStrings.updateFailedRowStatus[loc.language], systemImage: "exclamationmark.triangle.fill")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.orange)
                    .help(failureReason ?? UIStrings.updateFailedRowStatus[loc.language])
                if let conflictPath = toolkit.itemCaskConflicts[item.id] {
                    Button(UIStrings.fixConflict[loc.language]) {
                        toolkit.pendingCaskConflict = ToolkitController.CaskConflict(
                            item: item,
                            appPath: conflictPath,
                            detail: failureReason ?? ""
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                Button(UIStrings.retryUpdate[loc.language]) {
                    toolkit.retryItem(item)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(blocksNewLaunch)
            }
        case nil:
            Button(UIStrings.updateThis[loc.language]) {
                toolkit.updateSingle(item)
            }
            .buttonStyle(.bordered)
            .disabled(blocksNewLaunch)
        }
    }

    /// Stops this row's own run, so a single-item update that hangs is not a
    /// spinner the user can only get rid of by quitting the app. Only shown
    /// where there is genuinely something to stop (`canCancelItem`): a
    /// terminal-mode run is stopped in its own window, not from here.
    @ViewBuilder
    private var cancelRowButton: some View {
        if toolkit.canCancelItem(item.id) {
            Button {
                // Nothing has been started for a queued row yet, so there is
                // nothing to warn about - only a run already in flight can
                // leave a package half-installed.
                if rowStatus == .queued {
                    toolkit.cancelItemUpdate(item.id)
                } else {
                    showCancelConfirmation = true
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help(UIStrings.cancelUpdate[loc.language])
            .accessibilityLabel(Text(UIStrings.cancelUpdate[loc.language]))
        }
    }

    /// Headless updates run concurrently (Settings → General → "Aynı Anda
    /// Yapılabilecek Güncelleme Sayısı") - another row updating is never a
    /// reason to grey this one out, pressing it just queues it. Terminal
    /// mode stays single-flight (one visible window at a time), so it keeps
    /// the old behaviour of disabling every other row while it runs. Either
    /// way, a bulk "Update Everything" run still blocks new single-item
    /// launches - `updateSingle`/`installApp` queue them until it finishes.
    private var blocksNewLaunch: Bool {
        toolkit.preferences.runUpdatesInTerminal && toolkit.isUpdating
    }

    private var canUpdateHere: Bool { item.canUpdateInApp }

    private var ignoreType: String? {
        switch item.source {
        case .formula: return "brew"
        case .cask: return "cask"
        case .appStore, .manual: return "mas"
        case .sparkle, .github: return "sparkle"
        }
    }

    private var ignoreIdentifier: String {
        switch item.source {
        case .appStore: return item.id.replacingOccurrences(of: "mas:", with: "")
        case .manual: return item.id.replacingOccurrences(of: "manual:", with: "")
        default: return item.name
        }
    }

    @ViewBuilder
    private var iconView: some View {
        if let image = icons.icon(forAppNamed: item.name) {
            Image(nsImage: image)
                .resizable()
                .frame(width: 30, height: 30)
        } else {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.secondary.opacity(0.14))
                .frame(width: 30, height: 30)
                .overlay {
                    Image(systemName: item.source.symbol)
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
        }
    }
}
