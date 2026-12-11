import AppKit
import ApplicationServices
import SwiftUI
import UserNotifications

/// macOS privacy/system permissions relevant to `MacUpdaterGuide` and its
/// Terminal-launched Homebrew / Sparkle runs, with direct deep links into
/// System Settings.
enum SystemPermission: String, CaseIterable, Identifiable, Sendable {
    case appManagement
    case automation
    case notifications
    case fullDiskAccess

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .appManagement: return "app.badge.checkmark"
        case .automation: return "gearshape.2"
        case .notifications: return "bell.badge"
        case .fullDiskAccess: return "lock.shield"
        }
    }

    var title: Localized {
        switch self {
        case .appManagement: return UIStrings.permAppManagement
        case .automation: return UIStrings.permAutomation
        case .notifications: return UIStrings.permNotifications
        case .fullDiskAccess: return UIStrings.permFullDiskAccess
        }
    }

    var detail: Localized {
        switch self {
        case .appManagement: return UIStrings.permAppManagementHelp
        case .automation: return UIStrings.permAutomationHelp
        case .notifications: return UIStrings.permNotificationsHelp
        case .fullDiskAccess: return UIStrings.permFullDiskAccessHelp
        }
    }

    var settingsURL: URL? {
        switch self {
        case .appManagement:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")
        case .automation:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
        case .notifications:
            return URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        case .fullDiskAccess:
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
        }
    }
}

enum PermissionCheckState: Equatable, Sendable {
    case granted
    case denied
    case unknown
}

/// Non-prompting macOS permission probes. Never asks the user for consent;
/// returns `.unknown` when macOS provides no silent query API (e.g. App
/// Management) or when the target app is not running (Automation).
enum SystemPermissionProbe {
    static func check(_ permission: SystemPermission) async -> PermissionCheckState {
        switch permission {
        case .notifications:
            guard Bundle.main.bundleURL.pathExtension == "app" else { return .unknown }
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            switch settings.authorizationStatus {
            case .authorized, .provisional: return .granted
            case .denied, .notDetermined: return .denied
            @unknown default: return .unknown
            }
        case .automation:
            return checkTerminalAutomation()
        case .fullDiskAccess:
            return checkFullDiskAccess()
        case .appManagement:
            // macOS exposes no non-prompting API for Privacy_AppBundles.
            return .unknown
        }
    }

    private static func checkTerminalAutomation() -> PermissionCheckState {
        let bundleID = "com.apple.Terminal"
        guard let data = bundleID.data(using: .utf8) else { return .unknown }
        var targetDesc = AEDesc()
        let createStatus = data.withUnsafeBytes { rawBuffer -> OSErr in
            guard let baseAddress = rawBuffer.baseAddress else { return OSErr(paramErr) }
            return AECreateDesc(
                DescType(typeApplicationBundleID),
                baseAddress,
                rawBuffer.count,
                &targetDesc
            )
        }
        guard createStatus == OSErr(noErr) else { return .unknown }
        defer { AEDisposeDesc(&targetDesc) }

        let status = AEDeterminePermissionToAutomateTarget(
            &targetDesc,
            AEEventClass(typeWildCard),
            AEEventID(typeWildCard),
            false
        )
        switch status {
        case noErr:
            return .granted
        case OSStatus(errAEEventNotPermitted), OSStatus(errAEEventWouldRequireUserConsent):
            return .denied
        default:
            return .unknown
        }
    }

    private static func checkFullDiskAccess() -> PermissionCheckState {
        let home = FileManager.default.homeDirectoryForCurrentUser.path(percentEncoded: false)
        let probePaths = [
            "\(home)/Library/Application Support/com.apple.TCC/TCC.db",
            "\(home)/Library/Safari/Bookmarks.plist",
            "\(home)/Library/Safari/CloudTabs.db"
        ]
        var sawExisting = false
        for path in probePaths where FileManager.default.fileExists(atPath: path) {
            sawExisting = true
            let fd = open(path, O_RDONLY)
            if fd >= 0 {
                close(fd)
                return .granted
            }
        }
        return sawExisting ? .denied : .unknown
    }
}

/// Settings card showing required/optional macOS permissions with live status
/// checkmarks (where macOS allows non-prompting checks) and direct buttons to
/// open the corresponding System Settings pane.
struct PermissionsSettingsCard: View {
    @Environment(LocalizationStore.self) private var loc

    @State private var states: [SystemPermission: PermissionCheckState] = [:]

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(UIStrings.sectionPermissions[loc.language])
                            .font(.headline)
                        Text(UIStrings.sectionPermissionsHelp[loc.language])
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Button {
                        Task { await refreshStatuses() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .help(UIStrings.refreshNow[loc.language])
                    .accessibilityLabel(Text(UIStrings.refreshNow[loc.language]))

                    Button(UIStrings.openPrivacySettings[loc.language]) {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .controlSize(.small)
                }

                Divider()

                VStack(spacing: 0) {
                    ForEach(Array(SystemPermission.allCases.enumerated()), id: \.element.id) { index, permission in
                        if index > 0 { Divider().padding(.vertical, 6) }
                        permissionRow(permission)
                    }
                }
            }
        }
        .task {
            await refreshStatuses()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refreshStatuses() }
        }
    }

    private func permissionRow(_ permission: SystemPermission) -> some View {
        let state = states[permission] ?? .unknown

        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: state == .granted ? "checkmark.circle.fill" : permission.symbol)
                .font(.title3)
                .foregroundStyle(state == .granted ? .green : .secondary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(permission.title[loc.language])
                        .font(.body.weight(.medium))

                    statusBadge(for: state)
                }

                Text(permission.detail[loc.language])
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button(UIStrings.openPermissionPane[loc.language]) {
                if let url = permission.settingsURL {
                    NSWorkspace.shared.open(url)
                }
            }
            .controlSize(.small)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func statusBadge(for state: PermissionCheckState) -> some View {
        switch state {
        case .granted:
            Label(UIStrings.permStatusAllowed[loc.language], systemImage: "checkmark")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.green)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.green.opacity(0.14)))
        case .denied:
            Text(UIStrings.permStatusOff[loc.language])
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.orange)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.orange.opacity(0.14)))
        case .unknown:
            Text(UIStrings.permStatusCheck[loc.language])
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.secondary.opacity(0.12)))
        }
    }

    private func refreshStatuses() async {
        for permission in SystemPermission.allCases {
            states[permission] = await SystemPermissionProbe.check(permission)
        }
    }
}
