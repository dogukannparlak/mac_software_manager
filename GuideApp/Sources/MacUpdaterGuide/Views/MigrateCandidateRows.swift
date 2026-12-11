import SwiftUI

// MARK: - Rows

struct SectionHeading: View {
    let title: String
    let detail: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(tint == .secondary ? AnyShapeStyle(.secondary) : AnyShapeStyle(tint))
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }
}

/// One actionable candidate: what it is, how sure the pairing is, and the
/// button that moves it.
struct CandidateRow: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit

    let candidate: MigrationCandidate
    /// `nil` in the sections that have no bulk action - see `confirmSection`.
    var isSelected: Binding<Bool>?
    var showsVersions: Bool = false
    let action: () -> Void

    private var status: ToolkitController.ItemUpdateStatus? {
        toolkit.migrationStatus(for: candidate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                if let isSelected {
                    Toggle(candidate.appName, isOn: isSelected)
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                        .disabled(status != nil)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(candidate.appName)
                            .font(.body.weight(.medium))

                        Text(candidate.token)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)

                        if !candidate.match.isVerified { unverifiedBadge }
                    }

                    if showsVersions { versions }

                    Text(candidate.match.label[loc.language])
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                trailing
            }

            if let reason = toolkit.migrationFailureReason(for: candidate), status == .failed {
                Text(reason.text(for: loc.language))
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 7)
    }

    /// The `token` match is the one the engine cannot vouch for - it resolved
    /// a name-derived guess to *a* cask and nothing confirmed it is this
    /// application. The link is the point of the badge: it is how the user
    /// checks before pressing a button that replaces an app.
    private var unverifiedBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "questionmark.circle.fill")
            Text(UIStrings.migrateUnverified[loc.language])
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(.orange)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background {
            Capsule().fill(Color.orange.opacity(0.14))
        }
        .help(UIStrings.migrateUnverifiedDetail[loc.language])
    }

    private var versions: some View {
        HStack(spacing: 6) {
            versionChip(UIStrings.migrateInstalledVersion[loc.language], candidate.installedVersion)
            Image(systemName: "arrow.right")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            versionChip(UIStrings.migrateCaskVersion[loc.language], candidate.caskVersion)
        }
    }

    private func versionChip(_ label: String, _ version: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .foregroundStyle(.tertiary)
            Text(version.isEmpty ? "—" : version)
                .foregroundStyle(.secondary)
        }
        .font(.caption.monospaced())
    }

    @ViewBuilder
    private var trailing: some View {
        HStack(spacing: 10) {
            if let url = candidate.caskPageURL {
                Link(destination: url) {
                    Image(systemName: "arrow.up.right.square")
                }
                .help(UIStrings.migrateViewCask[loc.language])
                .accessibilityLabel(Text(UIStrings.migrateViewCask[loc.language]))
            }

            switch status {
            case .queued:
                Text(UIStrings.queuedRowStatus[loc.language])
                    .font(.caption)
                    .foregroundStyle(.secondary)
                cancelRowButton
            case .updating:
                ProgressView()
                    .controlSize(.small)
                cancelRowButton
            case .succeeded:
                Label(UIStrings.migrateDone[loc.language], systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            case .failed:
                Label(UIStrings.migrateFailed[loc.language], systemImage: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            case nil:
                Button(UIStrings.migrateOne[loc.language], action: action)
            }
        }
    }

    @ViewBuilder
    private var cancelRowButton: some View {
        if toolkit.canCancelMigration(for: candidate) {
            Button {
                toolkit.cancelMigration(for: candidate)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help(UIStrings.cancelUpdate[loc.language])
            .accessibilityLabel(Text(UIStrings.cancelUpdate[loc.language]))
        }
    }
}

/// A candidate nothing can be done about: name, why, and where to read more.
/// No button, because there is no action that would work.
struct BlockedRow: View {
    @Environment(LocalizationStore.self) private var loc

    let candidate: MigrationCandidate

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(candidate.appName)
                        .font(.body.weight(.medium))
                    Text(candidate.token)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                    Text(candidate.state.label[loc.language])
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background { Capsule().fill(Color.secondary.opacity(0.14)) }
                }

                Text(candidate.state.detail[loc.language])
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                // The one blocked state with something the user can still do
                // themselves. The engine will not run sudo from a headless
                // run, so the command has to be here to be copied.
                if candidate.state == .needsRoot {
                    Text(String(format: UIStrings.migrateRunYourselfFormat[loc.language], candidate.token))
                        .font(.caption.monospaced())
                        .foregroundStyle(.tertiary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)

            if let url = candidate.caskPageURL {
                Link(destination: url) {
                    Image(systemName: "arrow.up.right.square")
                }
                .help(UIStrings.migrateViewCask[loc.language])
                .accessibilityLabel(Text(UIStrings.migrateViewCask[loc.language]))
            }
        }
        .padding(.vertical, 7)
    }
}

// MARK: - Confirmation

/// The gate in front of the one destructive path on this page.
///
/// A `version-mismatch` move is not an adoption: Homebrew downloads its own
/// copy and puts it where the user's application was. That is worth a sentence
/// and a second click - and, when the installed copy is the *newer* one, an
/// explicit warning, because the move is then a downgrade the user almost
/// certainly did not intend.
struct ReplaceConfirmationSheet: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(\.dismiss) private var dismiss

    let candidate: MigrationCandidate
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(String(format: UIStrings.migrateConfirmTitleFormat[loc.language], candidate.appName))
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
                .padding(.top, 20)

            VStack(alignment: .leading, spacing: 14) {
                Text(UIStrings.migrateConfirmBody[loc.language])
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    versionBox(UIStrings.migrateInstalledVersion[loc.language], candidate.installedVersion)
                    Image(systemName: "arrow.right").foregroundStyle(.tertiary)
                    versionBox(UIStrings.migrateCaskVersion[loc.language], candidate.caskVersion)
                }

                if isDowngrade {
                    Callout(role: .caution, text: UIStrings.migrateConfirmDowngrade[loc.language])
                }

                if !candidate.match.isVerified {
                    Callout(role: .caution, text: UIStrings.migrateUnverifiedDetail[loc.language])
                }
            }
            .padding(20)

            Divider()

            HStack {
                if let url = candidate.caskPageURL {
                    Link(UIStrings.migrateViewCask[loc.language], destination: url)
                }
                Spacer()
                Button(UIStrings.cancel[loc.language]) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(UIStrings.migrateConfirmAction[loc.language]) {
                    onConfirm()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 520)
    }

    /// Whether moving would take the user *back* a version.
    ///
    /// Both strings come straight off disk unnormalized (`Info.plist` and the
    /// cask's `version`), so this uses macOS' own version comparison rather
    /// than parsing them - and answers "no" whenever either side is missing or
    /// not a version at all, because a warning nobody can act on is worse than
    /// no warning.
    private var isDowngrade: Bool {
        guard !candidate.installedVersion.isEmpty, !candidate.caskVersion.isEmpty else { return false }
        return candidate.installedVersion.compare(
            candidate.caskVersion,
            options: .numeric
        ) == .orderedDescending
    }

    private func versionBox(_ label: String, _ version: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Text(version.isEmpty ? "—" : version)
                .font(.callout.monospaced())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        }
    }
}
