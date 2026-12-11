import AppKit
import SwiftUI

/// Which settings page the sidebar is showing.
enum SettingsSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case general
    case updates
    case tracked
    case tokenMap
    case migrate
    case ignored
    case advanced
    case uninstall
    case about

    var id: String { rawValue }

    var title: Localized {
        switch self {
        case .general: return UIStrings.tabGeneral
        case .updates: return UIStrings.tabUpdates
        case .tracked: return UIStrings.navTracked
        case .tokenMap: return UIStrings.navTokenMap
        case .migrate: return UIStrings.tabMigrate
        case .ignored: return UIStrings.tabIgnored
        case .advanced: return UIStrings.tabAdvanced
        case .uninstall: return UIStrings.tabUninstall
        case .about: return UIStrings.tabAbout
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .updates: return "arrow.triangle.2.circlepath"
        case .tracked: return "list.bullet.rectangle"
        case .tokenMap: return "arrow.left.arrow.right"
        case .migrate: return "arrow.right.doc.on.clipboard"
        case .ignored: return "eye.slash"
        case .advanced: return "wrench.and.screwdriver"
        case .uninstall: return "trash"
        case .about: return "info.circle"
        }
    }
}

// MARK: - General

struct GeneralSettingsPage: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit

    @State private var settings = ToolkitSettings()
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var loginItemError: String?

    var body: some View {
        @Bindable var localization = loc
        @Bindable var preferences = toolkit.preferences

        SettingsPage(
            symbol: "gearshape",
            title: UIStrings.tabGeneral[loc.language],
            subtitle: UIStrings.generalIntro[loc.language]
        ) {
            if let error = settings.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange)
            }
            Card {
                Form {
                    Picker(UIStrings.language[loc.language], selection: $localization.language) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.endonym).tag(language)
                        }
                    }

                    Picker(UIStrings.checkInterval[loc.language], selection: $preferences.refreshMinutes) {
                        ForEach(AppPreferences.intervalChoices, id: \.self) { minutes in
                            Text(AppPreferences.intervalLabel(minutes)[loc.language]).tag(minutes)
                        }
                    }
                }
                .formStyle(.columns)
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(UIStrings.sectionRunning[loc.language])
                        .font(.headline)

                    Toggle(isOn: $preferences.runUpdatesInTerminal) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(UIStrings.runInTerminal[loc.language])
                            Text(UIStrings.runInTerminalHelp[loc.language])
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Toggle(isOn: $preferences.autoOpenTerminalWhenRequired) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(UIStrings.autoOpenTerminal[loc.language])
                            Text(UIStrings.autoOpenTerminalHelp[loc.language])
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if preferences.runUpdatesInTerminal {
                        Divider()

                        Picker(UIStrings.terminal[loc.language], selection: Binding(
                            get: { settings.preferredTerminal },
                            set: { settings.preferredTerminal = $0; settings.save() }
                        )) {
                            ForEach(TerminalApp.allCases) { terminal in
                                Text(terminal.isInstalled
                                     ? terminal.displayName
                                     : "\(terminal.displayName) — \(UIStrings.notInstalled[loc.language])")
                                    .tag(terminal)
                            }
                        }

                        Text(UIStrings.terminalHelp[loc.language])
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Divider()

                    Picker(UIStrings.maxConcurrentUpdates[loc.language], selection: $preferences.maxConcurrentUpdates) {
                        ForEach(AppPreferences.maxConcurrentUpdatesChoices, id: \.self) { count in
                            Text("\(count)").tag(count)
                        }
                    }
                    Text(UIStrings.maxConcurrentUpdatesHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $preferences.hideDockIcon) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(UIStrings.hideDockIcon[loc.language])
                            Text(UIStrings.hideDockIconHelp[loc.language])
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Divider()

                    Toggle(isOn: Binding(
                        get: { launchAtLogin },
                        set: {
                            loginItemError = LaunchAtLogin.set($0)
                            launchAtLogin = LaunchAtLogin.isEnabled
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(UIStrings.launchAtLogin[loc.language])
                            Text(UIStrings.launchAtLoginHelp[loc.language])
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if LaunchAtLogin.requiresApproval || loginItemError != nil {
                        HStack(spacing: 8) {
                            Label(UIStrings.launchAtLoginBlocked[loc.language],
                                  systemImage: "exclamationmark.triangle")
                                .font(.caption)
                                .foregroundStyle(.orange)
                            Button(UIStrings.openLoginItems[loc.language]) {
                                LaunchAtLogin.openLoginItemsSettings()
                            }
                            .controlSize(.small)
                        }
                    }
                }
            }

            PermissionsSettingsCard()
        }
        .task {
            settings.load()
            launchAtLogin = LaunchAtLogin.isEnabled
        }
    }
}

// MARK: - Updates

struct UpdateSettingsPage: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit

    @State private var settings = ToolkitSettings()

    var body: some View {
        SettingsPage(
            symbol: "arrow.triangle.2.circlepath",
            tint: .green,
            title: UIStrings.tabUpdates[loc.language],
            subtitle: UIStrings.updatesIntro[loc.language]
        ) {
            if let error = settings.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange)
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    settingToggle(
                        \.masEnabled,
                        title: UIStrings.appStoreUpdates,
                        help: UIStrings.appStoreHelp
                    )
                    Divider()
                    settingToggle(
                        \.cleanupEnabled,
                        title: UIStrings.cleanup,
                        help: UIStrings.cleanupHelp
                    )
                    Divider()
                    settingToggle(
                        \.autoInstallApps,
                        title: UIStrings.autoInstall,
                        help: UIStrings.autoInstallHelp
                    )

                    if settings.autoInstallApps {
                        Label(UIStrings.autoInstallWarning[loc.language], systemImage: "lock.shield")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Divider()
                    settingToggle(
                        \.otherSourcesEnabled,
                        title: UIStrings.otherSources,
                        help: UIStrings.otherSourcesHelp,
                        // The lists are cached: rebuild them so the CLI Tools
                        // page follows the switch now, not at the next refresh.
                        onChange: { toolkit.refresh(force: true) }
                    )

                    if settings.otherSourcesEnabled {
                        otherSourcePicker
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text(UIStrings.sectionToolkit[loc.language])
                        .font(.headline)

                    Picker("", selection: Binding(
                        get: { settings.channel },
                        set: { settings.channel = $0; settings.save() }
                    )) {
                        ForEach(UpdateChannel.allCases) { channel in
                            Text(channel.label[loc.language]).tag(channel)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Text(UIStrings.channelHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .task { settings.load() }
    }

    /// One checkbox per source beyond Homebrew. The last one left cannot be
    /// switched off: an empty list means "all" to the engine, so that is
    /// what the master switch above is for.
    private var otherSourcePicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(UIStrings.otherSourcesPick[loc.language])
                .font(.caption)
                .foregroundStyle(.secondary)

            ForEach(PackageSource.allCases.sorted { $0.sortRank < $1.sortRank }) { source in
                Toggle(source.label[loc.language], isOn: Binding(
                    get: { settings.otherSourceList.contains(source) },
                    set: { enabled in
                        if enabled {
                            settings.otherSourceList.insert(source)
                        } else {
                            settings.otherSourceList.remove(source)
                        }
                        settings.save()
                        toolkit.refresh(force: true)
                    }
                ))
                .toggleStyle(.checkbox)
                .disabled(settings.otherSourceList == [source])
            }
        }
        .padding(.leading, 22)
    }

    private func settingToggle(
        _ keyPath: ReferenceWritableKeyPath<ToolkitSettings, Bool>,
        title: Localized,
        help: Localized,
        onChange: (() -> Void)? = nil
    ) -> some View {
        Toggle(isOn: Binding(
            get: { settings[keyPath: keyPath] },
            set: { settings[keyPath: keyPath] = $0; settings.save(); onChange?() }
        )) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title[loc.language])
                Text(help[loc.language])
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
