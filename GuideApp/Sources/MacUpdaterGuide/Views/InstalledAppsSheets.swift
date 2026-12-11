import SwiftUI

struct AppLinkEditorSheet: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(InventoryStore.self) private var inventory
    @Environment(\.dismiss) private var dismiss

    let app: InstalledApp

    @State private var website: String
    @State private var repo: String

    init(app: InstalledApp) {
        self.app = app
        _website = State(initialValue: app.officialWebsiteURL?.absoluteString ?? "")
        _repo = State(initialValue: app.githubRepo ?? "")
    }

    private var trimmedWebsite: String { website.trimmingCharacters(in: .whitespaces) }
    private var trimmedRepo: String { repo.trimmingCharacters(in: .whitespaces) }

    private var websiteIsValid: Bool {
        trimmedWebsite.isEmpty || URL(string: trimmedWebsite)?.scheme == "https"
    }

    private var repoIsValid: Bool {
        trimmedRepo.isEmpty || trimmedRepo.split(separator: "/").count == 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path(percentEncoded: false)))
                    .resizable()
                    .frame(width: 28, height: 28)
                Text(String(format: UIStrings.editLinksTitleFormat[loc.language], app.name))
                    .font(.headline)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            Form {
                Section {
                    TextField(
                        UIStrings.officialWebsiteField[loc.language],
                        text: $website,
                        prompt: Text("https://example.com")
                    )
                    .font(.callout.monospaced())

                    if !websiteIsValid {
                        Label(UIStrings.invalidWebsiteURL[loc.language], systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    TextField(
                        UIStrings.githubRepoField[loc.language],
                        text: $repo,
                        prompt: Text("owner/repository")
                    )
                    .font(.callout.monospaced())

                    if !repoIsValid {
                        Label(UIStrings.invalidGithubRepo[loc.language], systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                } footer: {
                    Text(UIStrings.editLinksHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                if app.hasCustomLinks {
                    Button(UIStrings.resetToAutomatic[loc.language]) {
                        InstalledInventory.setLinkOverride(appName: app.name, website: nil, githubRepo: nil)
                        Task { await inventory.reload() }
                        dismiss()
                    }
                    .foregroundStyle(.red)
                }

                Spacer()
                Button(UIStrings.cancel[loc.language]) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(UIStrings.save[loc.language]) {
                    InstalledInventory.setLinkOverride(
                        appName: app.name,
                        website: trimmedWebsite.isEmpty ? nil : URL(string: trimmedWebsite),
                        githubRepo: trimmedRepo.isEmpty ? nil : trimmedRepo
                    )
                    Task { await inventory.reload() }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!websiteIsValid || !repoIsValid)
            }
            .padding(16)
        }
        .frame(width: 460)
    }
}

/// Sets how one specific app is checked for updates - the same rule
/// `TrackedAppsEditor` manages as a list, minus the step of finding this app
/// in that list first, since it is already on screen.
struct AppTrackingEditorSheet: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(\.dismiss) private var dismiss

    let app: InstalledApp

    @State private var method: TrackingMethod
    @State private var identifier: String
    @State private var hadExistingRule: Bool

    init(app: InstalledApp) {
        self.app = app

        if let existing = TrackedAppsStore.entry(forApp: app.name) {
            _method = State(initialValue: existing.method)
            _identifier = State(initialValue: existing.identifier)
            _hadExistingRule = State(initialValue: true)
        } else {
            // A reasonable starting point, not a rule until Save is pressed
            _method = State(initialValue: app.githubRepo != nil ? .github : .sparkle)
            _identifier = State(initialValue: app.githubRepo ?? "")
            _hadExistingRule = State(initialValue: false)
        }
    }

    private var identifierIsValid: Bool {
        switch method {
        case .skip: return true
        case .github: return identifier.split(separator: "/").count == 2
        case .sparkle: return URL(string: identifier)?.scheme == "https"
        case .homebrew: return !identifier.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path(percentEncoded: false)))
                    .resizable()
                    .frame(width: 28, height: 28)
                Text(String(format: UIStrings.editTrackingTitleFormat[loc.language], app.name))
                    .font(.headline)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            Form {
                Section {
                    Picker(UIStrings.method[loc.language], selection: $method) {
                        ForEach(TrackingMethod.allCases) { option in
                            Text(option.label[loc.language]).tag(option)
                        }
                    }

                    if method != .skip {
                        TextField(
                            method.identifierLabel[loc.language],
                            text: $identifier,
                            prompt: Text(method.identifierPrompt[loc.language])
                        )
                        .font(.callout.monospaced())

                        if !identifierIsValid {
                            Label(UIStrings.invalidIdentifier[loc.language], systemImage: "exclamationmark.triangle")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                } footer: {
                    Text(UIStrings.editTrackingHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                if hadExistingRule {
                    Button(UIStrings.removeRule[loc.language], role: .destructive) {
                        TrackedAppsStore.removeEntry(appName: app.name)
                        dismiss()
                    }
                }

                Spacer()
                Button(UIStrings.cancel[loc.language]) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(UIStrings.save[loc.language]) {
                    TrackedAppsStore.setEntry(appName: app.name, method: method, identifier: identifier)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!identifierIsValid)
            }
            .padding(16)
        }
        .frame(width: 460)
    }
}

/// Sets which Homebrew cask one specific app maps to - the same mapping
/// `TokenMapEditor` manages as a list, scoped to the app already on screen.
struct AppHomebrewMappingEditorSheet: View {
    @Environment(LocalizationStore.self) private var loc
    @Environment(InventoryStore.self) private var inventory
    @Environment(\.dismiss) private var dismiss

    let app: InstalledApp

    @State private var token: String
    @State private var hadExistingMapping: Bool

    init(app: InstalledApp) {
        self.app = app
        let existing = TokenMapStore.token(forApp: app.name)
        _token = State(initialValue: existing ?? app.token ?? "")
        _hadExistingMapping = State(initialValue: existing != nil)
    }

    private var trimmedToken: String { token.trimmingCharacters(in: .whitespaces) }
    private var isKnownCask: Bool { inventory.isKnownCask(trimmedToken) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path(percentEncoded: false)))
                    .resizable()
                    .frame(width: 28, height: 28)
                Text(String(format: UIStrings.editMappingTitleFormat[loc.language], app.name))
                    .font(.headline)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            Form {
                Section {
                    TextField(
                        UIStrings.caskToken[loc.language],
                        text: $token,
                        prompt: Text("logitech-g-hub")
                    )
                    .font(.callout.monospaced())

                    if !trimmedToken.isEmpty {
                        if isKnownCask {
                            Label(UIStrings.mappingValid[loc.language], systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        } else {
                            Label(UIStrings.mappingUnknownCask[loc.language], systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                } footer: {
                    Text(UIStrings.editMappingHelp[loc.language])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                if hadExistingMapping {
                    Button(UIStrings.removeRule[loc.language], role: .destructive) {
                        TokenMapStore.removeToken(appName: app.name)
                        Task { await inventory.reload() }
                        dismiss()
                    }
                }

                Spacer()
                Button(UIStrings.cancel[loc.language]) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(UIStrings.save[loc.language]) {
                    TokenMapStore.setToken(appName: app.name, token: trimmedToken)
                    Task { await inventory.reload() }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(trimmedToken.isEmpty)
            }
            .padding(16)
        }
        .frame(width: 460)
    }
}
