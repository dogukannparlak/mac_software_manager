import AppKit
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

/// Settings card showing required/optional macOS permissions with direct buttons
/// to open the corresponding System Settings pane.
struct PermissionsSettingsCard: View {
    @Environment(LocalizationStore.self) private var loc

    @State private var notificationsAllowed: Bool?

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
            await refreshNotificationStatus()
        }
    }

    private func permissionRow(_ permission: SystemPermission) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: permission.symbol)
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(permission.title[loc.language])
                        .font(.body.weight(.medium))

                    if permission == .notifications, let allowed = notificationsAllowed {
                        Text((allowed ? UIStrings.permStatusAllowed : UIStrings.permStatusOff)[loc.language])
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(allowed ? .green : .orange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(
                                Capsule().fill((allowed ? Color.green : Color.orange).opacity(0.14))
                            )
                    }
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

    private func refreshNotificationStatus() async {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsAllowed = settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
    }
}
