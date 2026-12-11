import AppKit
import SwiftUI

// MARK: - Ignored

struct IgnoredAppsPage: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit

    @State private var entries: [IgnoreList.Entry] = []
    @State private var snoozedEntries: [SnoozedVersionList.Entry] = []

    var body: some View {
        SettingsPage(
            symbol: "eye.slash",
            tint: .gray,
            title: UIStrings.tabIgnored[loc.language],
            subtitle: UIStrings.ignoredIntro[loc.language]
        ) {
            Card {
                if entries.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(UIStrings.noIgnoredApps[loc.language])
                            .font(.headline)
                        Text(UIStrings.noIgnoredAppsDetail[loc.language])
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                            if index > 0 { Divider().padding(.vertical, 2) }
                            HStack(spacing: 12) {
                                Image(systemName: symbol(for: entry.type))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20)

                                Text(entry.name)
                                    .font(.body.weight(.medium))

                                Text(sourceLabel(for: entry.type)[loc.language])
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                Spacer(minLength: 8)

                                Button(UIStrings.restore[loc.language]) {
                                    IgnoreList.remove(type: entry.type, id: entry.id)
                                    reload()
                                    toolkit.reload()
                                }
                                .controlSize(.small)
                            }
                            .padding(.vertical, 5)
                        }
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(UIStrings.snoozedVersionsTitle[loc.language])
                        .font(.headline)

                    if snoozedEntries.isEmpty {
                        Text(UIStrings.noSnoozedVersions[loc.language])
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(snoozedEntries.enumerated()), id: \.offset) { index, entry in
                                if index > 0 { Divider().padding(.vertical, 2) }
                                HStack(spacing: 12) {
                                    Image(systemName: symbol(for: entry.type))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 20)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.name)
                                            .font(.body.weight(.medium))
                                        Text("\(sourceLabel(for: entry.type)[loc.language]) · v\(entry.version)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer(minLength: 8)

                                    Button(UIStrings.restore[loc.language]) {
                                        toolkit.unsnoozeVersion(type: entry.type, id: entry.id)
                                        reload()
                                    }
                                    .controlSize(.small)
                                }
                                .padding(.vertical, 5)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task { reload() }
    }

    private func reload() {
        entries = IgnoreList.load().entries
        snoozedEntries = SnoozedVersionList.load().entries
    }

    private func symbol(for type: String) -> String {
        switch type {
        case "cask": return "shippingbox"
        case "mas": return "bag"
        case "brew": return "terminal"
        default: return "app"
        }
    }

    private func sourceLabel(for type: String) -> Localized {
        switch type {
        case "cask": return Localized("Homebrew cask", "Homebrew cask")
        case "brew": return Localized("Homebrew formula (pinned)", "Homebrew formülü (sabit)")
        case "mas": return Localized("App Store", "App Store")
        default: return Localized("Application", "Uygulama")
        }
    }
}

// MARK: - Advanced

struct AdvancedSettingsPage: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit
    @Environment(OnboardingStore.self) private var onboarding

    @State private var cacheSize = ""
    @State private var didResetCache = false

    var body: some View {
        @Bindable var preferences = toolkit.preferences

        return SettingsPage(
            symbol: "wrench.and.screwdriver",
            tint: .purple,
            title: UIStrings.tabAdvanced[loc.language],
            subtitle: UIStrings.advancedIntro[loc.language]
        ) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(UIStrings.sectionEngine[loc.language])
                        .font(.headline)

                    if let url = toolkit.scriptURL {
                        Text(url.path(percentEncoded: false))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Label(UIStrings.notFound[loc.language], systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }

                    HStack {
                        Button(UIStrings.locateAgain[loc.language]) { toolkit.relocateScript() }
                        Button(UIStrings.chooseManually[loc.language]) { chooseScript() }
                    }

                    Text(UIStrings.engineHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Divider()

                    // The sheet opens itself at launch when something required
                    // is missing, and never again once it has been dismissed
                    // for this version. This is the way back to it - for the
                    // user who pressed "Later" and changed their mind, and for
                    // one whose engine broke after setup rather than during it.
                    Button {
                        onboarding.present()
                    } label: {
                        Label(UIStrings.onboardingOpenWizard[loc.language], systemImage: "sparkles")
                    }

                    Text(UIStrings.onboardingWizardHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(UIStrings.sectionCache[loc.language])
                        .font(.headline)

                    LabeledContent(UIStrings.cacheSize[loc.language]) {
                        Text(cacheSize.isEmpty ? "—" : cacheSize)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Button {
                            toolkit.refresh(force: true)
                        } label: {
                            Label(UIStrings.refreshNow[loc.language], systemImage: "arrow.clockwise")
                        }
                        .disabled(toolkit.isRefreshing)

                        Button(role: .destructive) {
                            clearCache()
                        } label: {
                            Label(UIStrings.clearCache[loc.language], systemImage: "trash")
                        }

                        if didResetCache {
                            Label(UIStrings.cacheCleared[loc.language], systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                    }

                    Text(UIStrings.cacheHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(UIStrings.sectionFiles[loc.language])
                        .font(.headline)

                    Button {
                        NSWorkspace.shared.selectFile(
                            nil,
                            inFileViewerRootedAtPath: ToolkitPaths.supportDirectory.path(percentEncoded: false)
                        )
                    } label: {
                        Label(UIStrings.revealSupportFolder[loc.language], systemImage: "folder")
                    }

                    Text(UIStrings.filesHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // Bottom of the last settings page on purpose: this reveals a
            // page that can start real updates, so it is somewhere you end
            // up looking for rather than somewhere you pass through.
            Card {
                Toggle(isOn: $preferences.debugMode) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(UIStrings.debugMode[loc.language])
                        Text(UIStrings.debugModeHelp[loc.language])
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .task { measureCache() }
    }

    private func chooseScript() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = UIStrings.chooseScriptPrompt[loc.language]

        if panel.runModal() == .OK, let url = panel.url {
            ToolkitPaths.scriptOverride = url
            toolkit.relocateScript()
        }
    }

    private func measureCache() {
        guard let enumerator = FileManager.default.enumerator(
            at: ToolkitPaths.cacheDirectory,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]
        ) else { cacheSize = "—"; return }
        var total = 0
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            if values?.isRegularFile == true { total += values?.fileSize ?? 0 }
        }
        cacheSize = ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .file)
    }

    private func clearCache() {
        let directory = ToolkitPaths.cacheDirectory
        let fileManager = FileManager.default
        if let files = try? fileManager.contentsOfDirectory(atPath: directory.path(percentEncoded: false)) {
            for file in files where !(file == "progress-runs" && toolkit.isUpdating) {
                try? fileManager.removeItem(at: directory.appending(path: file))
            }
        } else {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        didResetCache = true
        measureCache()
        toolkit.refresh(force: true)
    }
}

// MARK: - About

struct AboutPage: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit
    @Environment(\.openURL) private var openURL

    @State private var updatePending = false
    @State private var settings = ToolkitSettings()

    var body: some View {
        SettingsPage(
            symbol: "info.circle",
            tint: .teal,
            title: UIStrings.tabAbout[loc.language],
            subtitle: GuideContent.appTagline[loc.language]
        ) {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent(UIStrings.appVersionLabel[loc.language]) {
                        Text(ToolkitVersion.appVersion).foregroundStyle(.secondary)
                    }
                    Divider()
                    LabeledContent(UIStrings.toolkitVersionLabel[loc.language]) {
                        Text(ToolkitVersion.read(from: toolkit.scriptURL) ?? "—")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            AppUpdateCard()

            HomebrewStatusCard()

            // The engine's own self-update. The engine bundled in the app is
            // updated with the app (AppUpdateCard above) and refuses to
            // replace itself, so this card only means something for a script
            // picked by hand under Settings › Advanced.
            if usesExternalEngine {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    if updatePending {
                        Label(UIStrings.toolkitUpdateAvailable[loc.language],
                              systemImage: "arrow.down.circle.fill")
                            .foregroundStyle(.orange)

                        Button {
                            toolkit.installToolkitUpdate()
                        } label: {
                            Label(UIStrings.installToolkitUpdate[loc.language],
                                  systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    Button {
                        Task {
                            await toolkit.checkToolkitUpdate()
                            updatePending = toolkit.toolkitUpdatePending
                        }
                    } label: {
                        Label(UIStrings.checkForToolkitUpdate[loc.language], systemImage: "sparkles")
                    }

                    Text(UIStrings.toolkitUpdateHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            }

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Button {
                            openURL(ToolkitVersion.projectURL)
                        } label: {
                            Label(UIStrings.visitProject[loc.language], systemImage: "link")
                        }
                        if let mirrorURL = ToolkitVersion.mirrorURL(username: settings.codebergUsername) {
                            Button {
                                openURL(mirrorURL)
                            } label: {
                                Label(UIStrings.visitMirror[loc.language], systemImage: "arrow.triangle.branch")
                            }
                        }
                        Spacer()
                    }

                    if ToolkitVersion.mirrorURL(username: settings.codebergUsername) == nil {
                        Text(UIStrings.mirrorNotConfigured[loc.language])
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .task {
            updatePending = toolkit.toolkitUpdatePending
            settings.load()
        }
    }

    private var usesExternalEngine: Bool {
        guard let script = toolkit.scriptURL else { return false }
        guard let bundled = BundledEngine.scriptURL else { return true }
        return script.standardizedFileURL.path(percentEncoded: false)
            != bundled.standardizedFileURL.path(percentEncoded: false)
    }
}

/// Homebrew's own version, and how stale its local database is.
///
/// Homebrew has no versioned releases to check for the way an app does -
/// `brew update` just pulls the latest commits - so what is worth showing is
/// *when that last happened*: every "outdated" list in this app is only as
/// accurate as this timestamp.
private struct HomebrewStatusCard: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit

    @State private var status: HomebrewStatus?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                LabeledContent(UIStrings.homebrewVersionLabel[loc.language]) {
                    Text(status?.version ?? "—").foregroundStyle(.secondary)
                }

                Divider()

                LabeledContent(UIStrings.homebrewDatabaseLabel[loc.language]) {
                    HStack(spacing: 6) {
                        if let status, let lastUpdated = status.lastUpdated {
                            if status.isStale {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                            }
                            Text(relativeTime(lastUpdated))
                                .foregroundStyle(status.isStale ? .orange : .secondary)
                        } else {
                            Text(UIStrings.neverChecked[loc.language])
                                .foregroundStyle(.orange)
                        }
                    }
                }

                Divider()

                HStack(spacing: 8) {
                    Button {
                        toolkit.checkHomebrewDatabase()
                    } label: {
                        Label(UIStrings.checkHomebrewNow[loc.language], systemImage: "shippingbox")
                    }
                    .disabled(toolkit.isUpdating)

                    if toolkit.isUpdating, toolkit.progress?.phase == .brewUpdate {
                        ProgressView().controlSize(.small)
                    }
                }

                if status?.isStale != false {
                    Text(UIStrings.homebrewStaleHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task(id: toolkit.snapshot.lastCheck) {
            status = HomebrewStatus.load()
        }
    }

    private func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: loc.language.rawValue)
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
