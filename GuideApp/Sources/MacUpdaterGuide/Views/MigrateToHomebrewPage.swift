import SwiftUI

/// Applications installed by hand that Homebrew could keep up to date instead,
/// and a way to hand each one over.
///
/// The page is built around one idea: **scanning changes nothing**. The engine
/// reads cask metadata and each bundle's `Info.plist` and reports what *would*
/// happen (see CACHE_FORMAT.md, "`migration_candidates`"), so the whole list
/// can be shown up front and the user picks from it. Nothing here is
/// speculative about the outcome either - a row says which of the six states
/// the engine worked out, and the two that cannot be acted on are shown with
/// their reason rather than hidden.
///
/// Three sections, because the three groups want three different things from
/// the reader: pick, decide, or just know.
struct MigrateToHomebrewPage: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit
    @Environment(InventoryStore.self) private var inventory

    /// Rows ticked for the bulk "Move Selected" button, by app name.
    @State private var selection: Set<String> = []
    /// The version-mismatch row waiting on its confirmation sheet. Replacing
    /// an app is the one destructive thing this page can do, so it never
    /// happens on a single click.
    @State private var confirming: MigrationCandidate?

    var body: some View {
        SettingsPage(
            symbol: "arrow.right.doc.on.clipboard",
            tint: .teal,
            title: UIStrings.tabMigrate[loc.language],
            subtitle: UIStrings.migrateIntro[loc.language]
        ) {
            if toolkit.engineSupportsMigration {
                scanCard
                results
            } else {
                engineTooOld
            }
        }
        .task { toolkit.loadMigrationCandidates() }
        // The migrated app is a cask now, so the installed-apps inventory is
        // stale. The controller does not own that store, so it bumps a counter
        // and this is what listens - see `ToolkitController.migrationsCompleted`.
        .onChange(of: toolkit.migrationsCompleted) {
            Task { await inventory.reload() }
        }
        .sheet(item: $confirming) { candidate in
            ReplaceConfirmationSheet(candidate: candidate) {
                toolkit.migrate(candidate: candidate, mode: .replace)
                selection.remove(candidate.appName)
            }
            .environment(loc)
        }
    }

    // MARK: - Engine gate

    /// An engine older than `EngineContract.migrationContract` has neither the
    /// scan nor the migrate action, so there is nothing to draw and no button
    /// worth offering - pressing one would just fail. Said plainly instead.
    private var engineTooOld: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Label(UIStrings.migrateEngineTooOld[loc.language], systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Text(UIStrings.migrateEngineTooOldDetail[loc.language])
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Scanning

    private var scanCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(UIStrings.migrateExplain[loc.language])
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    Button {
                        toolkit.scanMigration()
                    } label: {
                        Label(
                            toolkit.hasScannedMigration
                                ? UIStrings.migrateRescanButton[loc.language]
                                : UIStrings.migrateScanButton[loc.language],
                            systemImage: "magnifyingglass"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(toolkit.isScanningMigration)

                    if toolkit.isScanningMigration {
                        ProgressView()
                            .controlSize(.small)
                        Text(UIStrings.migrateScanning[loc.language])
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 0)
                }

                Text(UIStrings.migrateScanCost[loc.language])
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Results

    private var adoptable: [MigrationCandidate] {
        toolkit.migrationCandidates.filter { $0.state.isAdoptable }.sorted(by: byName)
    }
    private var needsConfirmation: [MigrationCandidate] {
        toolkit.migrationCandidates.filter { $0.state.needsConfirmation }.sorted(by: byName)
    }
    private var blocked: [MigrationCandidate] {
        toolkit.migrationCandidates.filter { $0.state.isBlocked }.sorted(by: byName)
    }

    private func byName(_ lhs: MigrationCandidate, _ rhs: MigrationCandidate) -> Bool {
        lhs.appName.lowercased() < rhs.appName.lowercased()
    }

    @ViewBuilder
    private var results: some View {
        if toolkit.migrationCandidates.isEmpty {
            // "Never scanned" and "scanned, found nothing" are different
            // answers and get different wording: one is an invitation, the
            // other is a clean result.
            ContentUnavailableView(
                (toolkit.hasScannedMigration
                    ? UIStrings.migrateNothingFound
                    : UIStrings.migrateNeverScanned)[loc.language],
                systemImage: toolkit.hasScannedMigration ? "checkmark.circle" : "magnifyingglass",
                description: Text(
                    (toolkit.hasScannedMigration
                        ? UIStrings.migrateNothingFoundDetail
                        : UIStrings.migrateNeverScannedDetail)[loc.language]
                )
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        } else {
            if !adoptable.isEmpty { adoptableSection }
            if !needsConfirmation.isEmpty { confirmSection }
            if !blocked.isEmpty { blockedSection }
        }
    }

    /// The only section with checkboxes: everything in it can be handed over
    /// with a plain adopt, which is non-destructive, so a bulk action over the
    /// lot of them is a reasonable thing to offer.
    private var adoptableSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(
                title: UIStrings.migrateSectionReady[loc.language],
                detail: UIStrings.migrateSectionReadyDetail[loc.language],
                symbol: "checkmark.circle.fill",
                tint: .green
            )

            Card {
                VStack(spacing: 0) {
                    ForEach(Array(adoptable.enumerated()), id: \.element.id) { index, candidate in
                        if index > 0 { Divider().padding(.vertical, 2) }
                        CandidateRow(
                            candidate: candidate,
                            isSelected: Binding(
                                get: { selection.contains(candidate.appName) },
                                set: { on in
                                    if on { selection.insert(candidate.appName) } else { selection.remove(candidate.appName) }
                                }
                            ),
                            action: {
                                toolkit.migrate(candidate: candidate, mode: .adopt)
                                selection.remove(candidate.appName)
                            }
                        )
                    }
                }
            }

            bulkBar
        }
    }

    private var selectedCandidates: [MigrationCandidate] {
        adoptable.filter { selection.contains($0.appName) }
    }

    private var bulkBar: some View {
        HStack(spacing: 12) {
            Button {
                // Every one of these goes through the same concurrency queue a
                // normal update uses, so "move eight" is eight queued runs at
                // the configured limit, not eight at once.
                for candidate in selectedCandidates {
                    toolkit.migrate(candidate: candidate, mode: .adopt)
                }
                selection.removeAll()
            } label: {
                Label(UIStrings.migrateSelected[loc.language], systemImage: "arrow.right.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedCandidates.isEmpty)

            Button(
                selection.isEmpty
                    ? UIStrings.migrateSelectAll[loc.language]
                    : UIStrings.migrateSelectNone[loc.language]
            ) {
                if selection.isEmpty {
                    selection = Set(adoptable.map(\.appName))
                } else {
                    selection.removeAll()
                }
            }

            if !selection.isEmpty {
                Text(String(format: UIStrings.migrateSelectedCountFormat[loc.language], selection.count))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    /// No checkboxes and no bulk action here on purpose: each of these
    /// replaces an application, and that is a decision per app.
    private var confirmSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(
                title: UIStrings.migrateSectionConfirm[loc.language],
                detail: UIStrings.migrateSectionConfirmDetail[loc.language],
                symbol: "exclamationmark.triangle.fill",
                tint: .orange
            )

            Card {
                VStack(spacing: 0) {
                    ForEach(Array(needsConfirmation.enumerated()), id: \.element.id) { index, candidate in
                        if index > 0 { Divider().padding(.vertical, 2) }
                        CandidateRow(
                            candidate: candidate,
                            isSelected: nil,
                            showsVersions: true,
                            action: { confirming = candidate }
                        )
                    }
                }
            }
        }
    }

    /// Information only. These are listed rather than filtered out because
    /// "why is my app not here" is the question a filtered list creates, and
    /// the engine already worked out the answer.
    private var blockedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(
                title: UIStrings.migrateSectionBlocked[loc.language],
                detail: UIStrings.migrateSectionBlockedDetail[loc.language],
                symbol: "nosign",
                tint: .secondary
            )

            Card {
                VStack(spacing: 0) {
                    ForEach(Array(blocked.enumerated()), id: \.element.id) { index, candidate in
                        if index > 0 { Divider().padding(.vertical, 2) }
                        BlockedRow(candidate: candidate)
                    }
                }
            }
        }
    }
}
