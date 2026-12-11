import Foundation

/// Version-scoped snooze list (`type|id|skipped_version|name`).
/// Hides an item only while its pending version matches `skipped_version`;
/// when a newer release arrives, the item automatically reappears.
struct SnoozedVersionList: Sendable {
    struct Entry: Hashable, Sendable {
        let type: String
        let id: String
        let version: String
        let name: String
    }

    private(set) var entries: [Entry] = []

    static func load() -> SnoozedVersionList {
        guard let text = try? String(contentsOf: ToolkitPaths.snoozedVersionsFile, encoding: .utf8) else {
            return SnoozedVersionList()
        }
        return parse(text: text)
    }

    static func parse(text: String) -> SnoozedVersionList {
        var list = SnoozedVersionList()
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let fields = rawLine.components(separatedBy: "|")
            guard fields.count >= 3 else { continue }
            let type = fields[0].trimmingCharacters(in: .whitespaces)
            let identifier = fields[1].trimmingCharacters(in: .whitespaces)
            let version = fields[2].trimmingCharacters(in: .whitespaces)
            guard !type.isEmpty, !identifier.isEmpty, !version.isEmpty else { continue }
            let name = fields.count >= 4
                ? fields[3].trimmingCharacters(in: .whitespaces)
                : identifier
            list.entries.append(
                Entry(type: type, id: identifier, version: version, name: name.isEmpty ? identifier : name)
            )
        }
        return list
    }

    func isSnoozed(type: String, id: String, version: String) -> Bool {
        entries.contains { $0.type == type && $0.id == id && $0.version == version }
    }

    func isSnoozed(item: UpdateItem) -> Bool {
        let (type, identifier) = Self.key(for: item)
        return isSnoozed(type: type, id: identifier, version: item.newVersion)
    }

    static func key(for item: UpdateItem) -> (type: String, id: String) {
        switch item.source {
        case .formula:
            return ("brew", item.name)
        case .cask:
            return ("cask", item.name)
        case .appStore:
            return ("mas", String(item.id.dropFirst("mas:".count)))
        case .manual:
            return ("mas", String(item.id.dropFirst("manual:".count)))
        case .sparkle, .github:
            return ("sparkle", item.name)
        }
    }

    static func add(type: String, id: String, version: String, name: String) {
        var current = load().entries.filter { !($0.type == type && $0.id == id) }
        let safeVersion = version.replacingOccurrences(of: "|", with: "")
        let safeName = name.replacingOccurrences(of: "|", with: "")
        current.append(Entry(type: type, id: id, version: safeVersion, name: safeName))
        write(current)
    }

    static func remove(type: String, id: String) {
        let kept = load().entries.filter { !($0.type == type && $0.id == id) }
        write(kept)
    }

    private static func write(_ entries: [Entry]) {
        try? FileManager.default.createDirectory(
            at: ToolkitPaths.supportDirectory,
            withIntermediateDirectories: true
        )
        let lines = entries.map { "\($0.type)|\($0.id)|\($0.version)|\($0.name)" }
        let output = lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
        try? output.write(to: ToolkitPaths.snoozedVersionsFile, atomically: true, encoding: .utf8)
    }
}
