import AppKit
import Foundation
import Observation

/// A command line tool from Homebrew. No bundle, so no icon.
struct InstalledTool: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let version: String
    let isPinned: Bool
    /// True when `brew leaves` lists this formula - i.e. the user installed
    /// it directly, rather than it arriving as someone else's dependency.
    let isLeaf: Bool
    /// From `brew desc`, when the local description index has it.
    let description: String?
    let category: CLIToolCategory
    /// Only meaningful when `category == .libraries` - nil otherwise.
    let librarySubcategory: LibrarySubcategory?
}

/// Icons are read from disk, so they are fetched once and kept.
@Observable
@MainActor
final class AppIconCache {
    private var icons: [String: NSImage] = [:]

    func icon(for url: URL) -> NSImage {
        let key = url.path(percentEncoded: false)
        if let cached = icons[key] { return cached }

        let image = NSWorkspace.shared.icon(forFile: key)
        image.size = NSSize(width: 32, height: 32)
        icons[key] = image
        return image
    }

    /// Best-effort icon for an update entry, matched by application name.
    func icon(forAppNamed name: String) -> NSImage? {
        for directory in ["/Applications", "/Applications/Setapp"] {
            let candidate = "\(directory)/\(name).app"
            if FileManager.default.fileExists(atPath: candidate) {
                return icon(for: URL(filePath: candidate))
            }
        }
        return nil
    }
}

/// Holds the scan result for the whole app.
///
/// Each view used to scan `/Applications` itself, which meant a picker could
/// render before its own scan finished and appear empty. One store, loaded when
/// the app starts and refreshed with the update cache, removes that class of
/// bug and the repeated work along with it.
@Observable
@MainActor
final class InventoryStore {
    private(set) var apps: [InstalledApp] = []
    private(set) var tools: [InstalledTool] = []
    /// Everything outside Homebrew and the App Store - npm, pipx, uv, cargo,
    /// go, standalone tools and installer packages. Empty when the engine's
    /// OTHER_SOURCES_ENABLED is off.
    private(set) var otherPackages: [OtherPackage] = []
    private(set) var installedCaskTokens: Set<String> = []
    private(set) var isLoading = false
    private var scanGeneration = 0
    private var pendingReload = false

    /// Applications a tracking rule or a name mapping can sensibly apply to.
    var ruleCandidates: [InstalledApp] {
        apps.filter { $0.source == .manual || $0.source == .homebrew }
    }

    func load() async {
        if isLoading {
            pendingReload = true
            return
        }
        await reload()
    }

    /// Rescans as the update cache changes or a new mapping is saved.
    func reload() async {
        if isLoading {
            pendingReload = true
            return
        }
        repeat {
            pendingReload = false
            scanGeneration &+= 1
            let generation = scanGeneration
            isLoading = true

            let result = await Task.detached(priority: .userInitiated) {
                (
                    inventory: InstalledInventory.load(),
                    tokens: InstalledInventory.installedCaskTokens(),
                    others: OtherPackage.parse(
                        packages: InstalledInventory.cacheLines("other_packages"),
                        outdated: InstalledInventory.cacheLines("other_outdated")
                    )
                )
            }.value

            if generation == scanGeneration {
                apps = result.inventory.apps
                tools = result.inventory.tools
                otherPackages = result.others
                installedCaskTokens = result.tokens
            }
            isLoading = false
        } while pendingReload
    }

    /// Is this cask token actually installed?
    func isKnownCask(_ token: String) -> Bool {
        !token.isEmpty && installedCaskTokens.contains(token)
    }
}
