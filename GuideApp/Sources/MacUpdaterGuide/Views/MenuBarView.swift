import AppKit
import SwiftUI

/// The menu bar panel.
///
/// Deliberately read-only: it answers "what is waiting for me?" and offers the
/// two actions that belong to a glance - update now, or refresh the list.
/// Everything configurable lives in Settings, because working through nested
/// menu bar submenus to change a preference is miserable.
struct MenuBarView: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(ToolkitController.self) private var toolkit
    @Environment(NavigationStore.self) private var navigation
    @Environment(AppUpdater.self) private var appUpdater
    @Environment(InventoryStore.self) private var inventory
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            // While a run is in flight, say which package it is on. This is the
            // one thing the terminal window cannot tell you at a glance.
            if let progress = toolkit.progress, progress.state != .done || toolkit.isUpdating {
                ProgressBanner(progress: progress, compact: true)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }

            // Refreshing and updating both start from here, so their failures
            // have to be readable from here too - the window may never be
            // opened at all.
            if let failure = toolkit.lastFailure {
                FailureBanner(
                    failure: failure,
                    onDismiss: { toolkit.dismissFailure() },
                    compact: true,
                    onRecover: { toolkit.recover(from: $0) }
                )
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }

            Divider()

            if !toolkit.isToolkitInstalled {
                notInstalled
            } else if totalPending == 0 {
                emptyState
            } else {
                updateList
            }

            Divider()
            footer
        }
        .frame(width: 340)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            IconTile(symbol: headerSymbol, size: 30, tint: headerTint)

            VStack(alignment: .leading, spacing: 1) {
                Text(headerTitle)
                    .font(.headline)

                Text(lastCheckText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if totalPending > 0 && toolkit.snapshot.hasQueryFailures {
                    Text(UIStrings.updateQueryFailed[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            if toolkit.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var headerSymbol: String {
        if totalPending > 0 { return "arrow.down.circle.fill" }
        if toolkit.isRefreshing { return "arrow.clockwise" }
        if toolkit.snapshot.hasQueryFailures { return "exclamationmark.circle" }
        return toolkit.snapshot.isVerified ? "checkmark.circle.fill" : "questionmark.circle"
    }

    private var headerTint: Color {
        if totalPending > 0 || toolkit.snapshot.hasQueryFailures { return .orange }
        return !toolkit.isRefreshing && toolkit.snapshot.isVerified ? .green : .secondary
    }

    private var headerTitle: String {
        if totalPending == 0 {
            return (toolkit.isRefreshing ? UIStrings.checkingForUpdates : toolkit.snapshot.emptyStateTitle)[loc.language]
        }
        return String(
            format: UIStrings.updatesWaitingFormat[loc.language],
            totalPending
        )
    }

    private var lastCheckText: String {
        guard let date = toolkit.snapshot.lastCheck else {
            return UIStrings.neverChecked[loc.language]
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: loc.language.rawValue)
        formatter.unitsStyle = .full
        return String(
            format: UIStrings.lastCheckedFormat[loc.language],
            formatter.localizedString(for: date, relativeTo: Date())
        )
    }

    // MARK: - States

    private var notInstalled: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(UIStrings.toolkitNotFound[loc.language], systemImage: "questionmark.folder")
                .font(.callout.weight(.medium))

            Text(UIStrings.toolkitNotFoundDetail[loc.language])
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
    }

    private var emptyState: some View {
        HStack(spacing: 8) {
            Image(systemName: headerSymbol)
                .foregroundStyle(headerTint)
            let detail = toolkit.snapshot.emptyStateDetail ?? toolkit.snapshot.emptyStateTitle
            Text((toolkit.isRefreshing ? UIStrings.checkingForUpdates : detail)[loc.language])
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
    }

    private var updateList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !toolkit.snapshot.appGroups.isEmpty {
                    domainHeader(title: UIStrings.navInstalled[loc.language], symbol: "square.grid.2x2.fill")
                    ForEach(toolkit.snapshot.appGroups, id: \.source) { group in
                        subgroup(title: group.source.label[loc.language], symbol: group.source.symbol, items: group.items)
                    }
                }

                if !toolkit.snapshot.cliToolGroups.isEmpty {
                    domainHeader(title: UIStrings.navCLITools[loc.language], symbol: "terminal.fill")
                    ForEach(toolkit.snapshot.cliToolGroups, id: \.category) { group in
                        subgroup(title: group.category.label[loc.language], symbol: group.category.symbol, items: group.items)
                    }
                }

                if !otherUpdateGroups.isEmpty {
                    domainHeader(title: UIStrings.otherSourcesSection[loc.language], symbol: "square.stack.3d.up")
                    ForEach(otherUpdateGroups, id: \.source) { group in
                        VStack(alignment: .leading, spacing: 6) {
                            subgroupHeader(title: group.source.label[loc.language], symbol: group.source.symbol)
                            ForEach(group.packages) { package in
                                if let latestVersion = package.latestVersion {
                                    MenuBarUpdateRow(
                                        symbol: package.source.symbol,
                                        name: package.name,
                                        currentVersion: package.version,
                                        newVersion: latestVersion
                                    )
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 12)
        }
        // Explicit bound so this ScrollView reliably gets real space: left
        // implicit, it was the most "flexible" view competing against the
        // fixed-height header/footer for room in a size-to-fit popover, and
        // SwiftUI squeezed it down to a sliver - one item, clipped mid-row -
        // instead of showing a proper scrollable list.
        .frame(maxHeight: 420)
    }

    /// Top tier: Installed Apps vs CLI Tools - the same two pages the sidebar
    /// links to, so a category/source subgroup below reads as "which section
    /// of the app would I find this in", not an unfamiliar new taxonomy.
    private func domainHeader(title: String, symbol: String) -> some View {
        Label(title.uppercased(with: Locale(identifier: loc.language.rawValue)), systemImage: symbol)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 14)
    }

    /// Second tier: install source for an app group, `CLIToolCategory` for a
    /// CLI tool group - whichever the caller passes in.
    private func subgroup(title: String, symbol: String, items: [UpdateItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            subgroupHeader(title: title, symbol: symbol)

            ForEach(items) { item in
                MenuBarUpdateRow(
                    symbol: item.source.symbol,
                    name: item.name,
                    currentVersion: item.currentVersion,
                    newVersion: item.newVersion,
                    link: item.link
                )
            }
        }
    }

    private func subgroupHeader(title: String, symbol: String) -> some View {
        Label(title.uppercased(with: Locale(identifier: loc.language.rawValue)), systemImage: symbol)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
    }

    // MARK: - Footer

    /// npm, pipx, uv, Cargo and self-updating tools with an update waiting -
    /// part of "Update Everything" (`ToolkitController.updateEverything`).
    private var otherUpdates: [OtherPackage] { inventory.otherPackages.filter(\.isOutdated) }

    private var totalPending: Int { toolkit.snapshot.count + otherUpdates.count }

    private var otherUpdateGroups: [(source: PackageSource, packages: [OtherPackage])] {
        Dictionary(grouping: otherUpdates, by: \.source)
            .map { source, packages in
                (source: source, packages: packages.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
            }
            .sorted { $0.source.sortRank < $1.source.sortRank }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            if toolkit.canUpdateEverything(otherPackages: otherUpdates) {
                MenuActionButton(
                    title: UIStrings.updateEverything[loc.language],
                    symbol: "arrow.triangle.2.circlepath",
                    isProminent: true
                ) {
                    toolkit.updateEverything(otherPackages: otherUpdates)
                }
                .disabled(toolkit.hasActiveBulkRun)
            }

            if totalPending > 0 {
                // A real native NSMenu flyout, not more SwiftUI - system
                // chrome, hover highlighting and outside-click dismissal all
                // come for free that way, matching every other macOS menu.
                // It stays a quick glance/one-tap-update list; the full
                // per-row progress bars and queueing live in the Updates
                // page, one tap away via its own "Open Full App" row.
                MenuActionButton(
                    title: String(format: UIStrings.pendingUpdatesFormat[loc.language], totalPending),
                    symbol: "list.bullet.rectangle",
                    showsDisclosure: true
                ) {
                    showPendingUpdatesMenu()
                }
            }

            MenuActionButton(
                title: UIStrings.refreshNow[loc.language],
                symbol: "arrow.clockwise"
            ) {
                toolkit.refresh(force: true)
            }

            // Only once a new version is downloaded and verified - the
            // checking and downloading are not worth a row here. Opens the
            // About page rather than installing straight from a menu: that
            // page says what will happen and why it may have to wait.
            if let version = appUpdater.readyVersion {
                MenuActionButton(
                    title: String(format: UIStrings.appUpdateMenuFormat[loc.language], version),
                    symbol: "arrow.down.app",
                    showsDisclosure: true
                ) {
                    navigation.show(.settings(.about))
                    openWindow(id: "guide")
                    NSApp.activate(ignoringOtherApps: true)
                }
            }

            MenuActionButton(
                title: UIStrings.openGuide[loc.language],
                symbol: "macwindow"
            ) {
                // In menu-bar-only mode there is no Dock icon to click, so the
                // window has to be pulled forward explicitly. Always lands on
                // Updates, the page people open the app for.
                navigation.show(.updates)
                openWindow(id: "guide")
                NSApp.activate(ignoringOtherApps: true)
            }

            MenuActionButton(
                title: UIStrings.settings[loc.language],
                symbol: "gearshape"
            ) {
                navigation.show(.settings(.general))
                openWindow(id: "guide")
                NSApp.activate(ignoringOtherApps: true)
            }

            Divider()
                .padding(.vertical, 4)

            MenuActionButton(
                title: UIStrings.quit[loc.language],
                symbol: "power"
            ) {
                NSApp.terminate(nil)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }

}

// MARK: - Pending Updates flyout (native NSMenu)

extension MenuBarView {
    /// Pops a real `NSMenu` at the mouse location - system-drawn chrome,
    /// hover highlighting and outside-click dismissal, the same as any other
    /// macOS menu, rather than another SwiftUI popover pretending to be one.
    private func showPendingUpdatesMenu() {
        buildPendingUpdatesMenu().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    private func buildPendingUpdatesMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let appGroups = toolkit.snapshot.appGroups
        let cliGroups = toolkit.snapshot.cliToolGroups

        if !appGroups.isEmpty {
            addSectionHeader(UIStrings.navInstalled[loc.language], to: menu)
            for group in appGroups {
                for item in group.items {
                    menu.addItem(menuItem(for: item))
                }
            }
        }

        if !cliGroups.isEmpty {
            if !appGroups.isEmpty { menu.addItem(.separator()) }
            addSectionHeader(UIStrings.navCLITools[loc.language], to: menu)
            for group in cliGroups {
                for item in group.items {
                    menu.addItem(menuItem(for: item))
                }
            }
        }

        addOtherUpdates(to: menu)

        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: UIStrings.openFullApp[loc.language], symbol: "macwindow") {
            navigation.show(.updates)
            openWindow(id: "guide")
            NSApp.activate(ignoringOtherApps: true)
        })

        return menu
    }

    private func addOtherUpdates(to menu: NSMenu) {
        let groups = otherUpdateGroups
        guard !groups.isEmpty else { return }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        addSectionHeader(UIStrings.otherSourcesSection[loc.language], to: menu)
        // Individual updates from these sources use the controls in the main window.
        for package in groups.flatMap(\.packages) {
            guard let latestVersion = package.latestVersion else { continue }
            let title = "\(package.name)  \(package.version) → \(latestVersion)"
            menu.addItem(readOnlyMenuItem(title: title, symbol: package.source.symbol))
        }
    }

    private func addSectionHeader(_ title: String, to menu: NSMenu) {
        let header = NSMenuItem(
            title: title.uppercased(with: Locale(identifier: loc.language.rawValue)),
            action: nil,
            keyEquivalent: ""
        )
        header.isEnabled = false
        menu.addItem(header)
    }

    /// Tapping a row updates it directly where that is possible - the same
    /// action its own row's "Update" button performs on the Updates page,
    /// just one tap closer. Anything that cannot be installed from here
    /// (App Store ghosts, GitHub-only releases without a direct download)
    /// opens its page instead, or is shown disabled with nowhere to go.
    ///
    /// Always in a terminal window: this flyout has no row of its own to put
    /// a spinner or an Updated/Failed result on, so running it invisibly in
    /// the background would leave no way to tell it is even happening.
    private func menuItem(for item: UpdateItem) -> NSMenuItem {
        let title = "\(item.name)  \(item.currentVersion) → \(item.newVersion)"

        if item.canUpdateInApp {
            return ClosureMenuItem(title: title, symbol: item.source.symbol) {
                toolkit.updateSingle(item, forceTerminal: true)
            }
        }
        if let link = item.link {
            return ClosureMenuItem(title: title, symbol: item.source.symbol) {
                NSWorkspace.shared.open(link)
            }
        }

        return readOnlyMenuItem(title: title, symbol: item.source.symbol)
    }

    private func readOnlyMenuItem(title: String, symbol: String) -> NSMenuItem {
        let plain = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        plain.isEnabled = false
        plain.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return plain
    }
}

/// `NSMenuItem` has no closure-based action, only target/action - this fills
/// that gap in a few lines instead of wiring up a separate target object.
private final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, symbol: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(invoke), keyEquivalent: "")
        target = self
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func invoke() { handler() }
}

/// Menu-style row button, matching the look of macOS menu items.
private struct MenuActionButton: View {
    let title: String
    let symbol: String
    var isProminent: Bool = false
    /// Set for a row that opens another screen rather than acting directly -
    /// the ">" macOS uses for "there's more over here", e.g. System Settings.
    var showsDisclosure: Bool = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .frame(width: 16)
                Text(title)
                    .fontWeight(isProminent ? .semibold : .regular)
                Spacer(minLength: 0)
                if showsDisclosure {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(background)
            }
            .foregroundStyle(isProminent && isHovering ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }

    private var background: Color {
        if isHovering {
            return isProminent ? Color.accentColor : Color.primary.opacity(0.08)
        }
        return isProminent ? Color.accentColor.opacity(0.12) : .clear
    }
}
