import Foundation

/// What an update run is doing right now.
///
/// The run itself happens in a terminal window, so the app cannot watch its
/// output directly. Instead the script writes one line to `cache/progress` and
/// this reads it - the menu bar can then name the package being installed
/// without taking the run away from the terminal, where the user can still see
/// everything and stop it.
struct UpdateProgress: Equatable, Sendable {

    enum State: String, Sendable {
        case running
        case done
        case failed
    }

    enum Phase: String, Sendable {
        case starting
        case brewUpdate = "brew-update"
        case analyze
        case brewUpgrade = "brew-upgrade"
        case masUpgrade = "mas-upgrade"
        case cleanup
        case verify
        case installApp = "install-app"
        case single
        /// The user-triggered sweep for applications Homebrew could manage
        /// (`scan_migration`, lib/migrate.sh). It steps through the apps on
        /// disk one at a time - see `canBeSilentForLong`.
        case scanMigration = "scan-migration"
        /// One application being handed over to a cask (`migrate_app`).
        case migrate
        case complete
        /// The run reached the end, but the verify pass found items that
        /// were still outdated - written by `progress_write_completion()`
        /// with `index` = how many failed and `total` = how many were
        /// attempted. Separate from `.complete` because `state` alone
        /// ("failed") would otherwise be paired with the label "Finished".
        case completeWithFailures = "complete-with-failures"
        /// The terminal the run was supposed to happen in never opened, so
        /// there is no run - written by `launch_in_terminal_or_report()`
        /// (lib/utils.sh) with `item` = the terminal app it tried.
        case launchFailed = "launch-failed"
        /// Same, for the one cause of it that the user can fix: macOS refused
        /// the Apple event because this app has no Automation permission for
        /// that terminal (osascript error -1743). Separate from
        /// `.launchFailed` because it is the only launch failure that comes
        /// with an instruction, and the instruction has to be localized -
        /// see `detail(for:)`.
        case terminalPermission = "terminal-permission"
        case unknown
        /// The toolkit process itself exited non-zero or was killed - caught on
        /// the Swift side (ToolkitController), not written by the shell script.
        /// Distinct from a stale "running" state: this means the process is
        /// definitely gone, not just quiet.
        case processError = "process-error"
        /// Set only by `ToolkitController.cancelUpdate()`, never written to
        /// the progress file - the user stopped this run on purpose, so it
        /// gets its own, non-alarming label instead of "Update failed".
        case cancelled
        /// Set only by `ToolkitController`'s progress watch, never written to
        /// the progress file: the run was asked for, but nothing of it ever
        /// reached `cache/progress` within `ProgressWatch.startupTimeout`.
        /// Distinct from `.processError` - there is no exit status here,
        /// nothing was ever seen to start.
        case notStarted = "not-started"

        var label: Localized {
            switch self {
            case .starting: return Localized("Starting…", "Başlıyor…")
            case .brewUpdate: return Localized("Refreshing Homebrew", "Homebrew yenileniyor")
            case .analyze: return Localized("Working out what to update", "Ne güncelleneceği belirleniyor")
            case .brewUpgrade: return Localized("Updating Homebrew packages", "Homebrew paketleri güncelleniyor")
            case .masUpgrade: return Localized("Updating App Store apps", "App Store uygulamaları güncelleniyor")
            case .cleanup: return Localized("Cleaning up", "Temizleniyor")
            case .verify: return Localized("Checking the results", "Sonuçlar kontrol ediliyor")
            case .installApp: return Localized("Installing", "Kuruluyor")
            case .single: return Localized("Updating", "Güncelleniyor")
            case .scanMigration:
                return Localized(
                    "Looking for apps Homebrew could manage",
                    "Homebrew'in yönetebileceği uygulamalar aranıyor"
                )
            case .migrate:
                return Localized("Moving to Homebrew", "Homebrew'e taşınıyor")
            case .complete: return Localized("Finished", "Bitti")
            case .completeWithFailures:
                return Localized("Finished with errors", "Hatalarla bitti")
            case .launchFailed:
                return Localized("Could not open the terminal", "Terminal açılamadı")
            case .terminalPermission:
                return Localized("Terminal permission needed", "Terminal izni gerekli")
            case .unknown: return Localized("Working…", "Çalışıyor…")
            case .processError: return Localized("Update failed", "Güncelleme başarısız oldu")
            case .cancelled: return Localized("Cancelled", "İptal edildi")
            case .notStarted:
                return Localized("Update did not start", "Güncelleme başlamadı")
            }
        }

        /// Whether this phase can legitimately produce nothing for a long
        /// time: it is waiting on one download or one build, not stepping
        /// through a list of them. Picks which `staleAfter` window applies -
        /// see the two constants below.
        var canBeSilentForLong: Bool {
            switch self {
            case .brewUpgrade, .masUpgrade, .installApp, .single:
                return true
            // A phase this build does not know comes from a newer writer, so
            // there is nothing to base "should have written by now" on -
            // guessing "quick" here would risk calling a live run dead.
            case .unknown:
                return true
            // Both migration phases step through work and write as they go:
            // the scan moves from app to app, and a migration is a single
            // `brew install --cask --adopt` that Homebrew reports on. Neither
            // sits on one long silent download, so silence in either really is
            // a run that died. Before these cases existed both fell through to
            // `.unknown` and inherited the 2h15m window, which left a dead
            // scan looking live for hours - and `startOrQueue` holds every
            // queued row behind any entry that still says `running`.
            case .starting, .brewUpdate, .analyze, .cleanup, .verify,
                 .scanMigration, .migrate,
                 .complete, .completeWithFailures, .launchFailed,
                 .terminalPermission, .processError, .cancelled, .notStarted:
                return false
            }
        }
    }

    var state: State
    var phase: Phase
    var item: String
    var index: Int?
    var total: Int?
    /// Real byte progress for one cask's download (`cask_download_watch_start`,
    /// lib/cache.sh) - `nil` whenever the shell has not reported one, which is
    /// most of the time: a formula, a cask whose download URL or
    /// Content-Length could not be resolved, or a download that has not
    /// started writing yet. Distinct from `index`/`total` on purpose: those
    /// already carry batch position for `brew-upgrade`/`mas-upgrade`, and a
    /// single-item run has no batch to report.
    var bytesDone: Int64?
    var bytesTotal: Int64?
    /// When the line this was read from was last written, straight off the
    /// file's modification date. `ProgressWatch` needs it to tell an entry
    /// *this* run just wrote from one an earlier run left behind - reading a
    /// leftover "done|complete" as the current run's result is how a run that
    /// had not even started yet ended up reported as finished. Entries built
    /// in memory (cancelled, process-error) have no file behind them and keep
    /// the `.distantPast` default, which no freshness check can pass.
    var modified: Date = .distantPast

    /// The only format version this build understands. See CACHE_FORMAT.md -
    /// the shell writer (`PROGRESS_FORMAT_VERSION` in update_system.1h.sh)
    /// and this must agree, or `parse` fails closed instead of misreading.
    static let formatVersion = "v1"

    /// How long a `running` entry may go without being touched before it is
    /// read as a run that died. A run killed mid-flight (a closed terminal
    /// window, a panic, `kill -9`) never gets to write a final state, and
    /// without this the menu would claim to be busy forever - and
    /// `ToolkitController`'s per-item queue would wait forever behind a run
    /// that no longer exists.
    ///
    /// Two windows, because "has not been touched" means different things in
    /// different phases. The bookkeeping phases (`starting`, `analyze`,
    /// `verify`, ...) step through work and write as they go, so silence
    /// there is already suspicious. The phases below wait on one download or
    /// one build: `mas-upgrade` may legitimately be quiet for as long as
    /// `MAS_UPGRADE_TIMEOUT` (7200s, lib/utils.sh) and a single large
    /// `brew upgrade` package is no different. The one 15-minute window
    /// these replace declared exactly those runs failed *while they were
    /// still downloading*, and released the queue on top of them.
    ///
    /// A current toolkit re-stamps the file every
    /// `PROGRESS_HEARTBEAT_INTERVAL` seconds for as long as the run is alive
    /// (`progress_heartbeat_start`, lib/cache.sh), so neither window is
    /// reachable by a living run and a dead one is caught within
    /// `staleAfterQuick` at worst. `staleAfterLong` is what remains for a
    /// toolkit installed before that heartbeat existed, where a long quiet
    /// phase really is normal.
    static let staleAfterQuick: TimeInterval = 15 * 60
    static let staleAfterLong: TimeInterval = 2 * 60 * 60 + 15 * 60

    static func staleAfter(for phase: Phase) -> TimeInterval {
        phase.canBeSilentForLong ? staleAfterLong : staleAfterQuick
    }

    var isRunning: Bool { state == .running }

    /// "Updating Homebrew packages" / "Could not move to Homebrew"
    func title(for language: AppLanguage) -> String {
        if state == .failed {
            switch phase {
            case .migrate:
                return Localized("Could not move to Homebrew", "Homebrew'e taşınamadı")[language]
            case .scanMigration:
                return Localized("Migration scan failed", "Taşıma taraması başarısız oldu")[language]
            case .installApp:
                return Localized("Install failed", "Kurulum başarısız oldu")[language]
            case .starting, .brewUpdate, .analyze, .brewUpgrade, .masUpgrade,
                 .cleanup, .verify, .single, .unknown:
                return Localized("Update failed", "Güncelleme başarısız oldu")[language]
            case .complete, .completeWithFailures, .launchFailed,
                 .terminalPermission, .processError, .cancelled, .notStarted:
                return phase.label[language]
            }
        }
        return phase.label[language]
    }

    /// "awscli (3 of 8)", or "3 of 8 failed" once a run has finished badly.
    func detail(for language: AppLanguage) -> String? {
        // A finished-with-failures entry carries counts, not a package name:
        // index is the failure count, total the number of items attempted.
        // Running them through the generic "(3 of 8)" wording below would
        // read as progress through a batch, so this phase words its own.
        if phase == .completeWithFailures, let failed = index, failed > 0 {
            if let total, total > 0 {
                let format = Localized("%d of %d failed", "%d / %d başarısız")[language]
                return String(format: format, failed, total)
            }
            return String(format: UIStrings.historyFailedFormat[language], failed)
        }

        // The one phase whose detail is an instruction rather than a name.
        // `item` is the terminal app macOS refused to drive; what the user
        // needs is where to grant it, in their own language - which is why
        // the shell writes the app name and leaves the wording here.
        if phase == .terminalPermission {
            let format = Localized(
                "Allow %@ under System Settings > Privacy & Security > Automation",
                "%@ için Sistem Ayarları > Gizlilik ve Güvenlik > Otomasyon'dan izin verin"
            )[language]
            return String(format: format, item.isEmpty ? "Terminal" : item)
        }

        var parts: [String] = []
        if !item.isEmpty { parts.append(item) }

        if let index, let total, total > 0 {
            let format = Localized("%d of %d", "%d / %d")[language]
            parts.append("(" + String(format: format, index, total) + ")")
        }

        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    var fractionCompleted: Double? {
        guard let index, let total, total > 0 else { return nil }
        return min(1.0, Double(index) / Double(total))
    }

    /// Real download completion, when the shell has reported both halves.
    /// Capped below 1.0 for the same reason the simulated per-row fraction
    /// is (`ToolkitController.beginFractionSimulation`): only the row
    /// actually resolving may claim "done".
    var downloadFraction: Double? {
        guard let bytesDone, let bytesTotal, bytesTotal > 0 else { return nil }
        return min(0.99, Double(bytesDone) / Double(bytesTotal))
    }

    // MARK: - Reading

    static func load(from url: URL = ToolkitPaths.cacheFile("progress")) -> UpdateProgress? {
        let path = url.path(percentEncoded: false)

        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
              let modified = attributes[.modificationDate] as? Date,
              let raw = try? String(contentsOf: url, encoding: .utf8) else {
            return nil
        }

        return parse(raw: raw, modified: modified)
    }

    /// Without an app-owned watch, prefer active work. This also finds
    /// terminal runs still working after the user reopened the app.
    static func loadUnwatched() -> UpdateProgress? {
        let shared = load()
        let files = (try? FileManager.default.contentsOfDirectory(
            at: ToolkitPaths.progressRunsDirectory, includingPropertiesForKeys: nil
        )) ?? []
        let active = files.lazy
            .filter { UUID(uuidString: $0.lastPathComponent) != nil }
            .compactMap { load(from: $0) }
            .filter(\.isRunning)
            .max { $0.modified < $1.modified }
        guard let active, let shared else { return active ?? shared }
        return !shared.isRunning || active.modified > shared.modified ? active : shared
    }

    /// The parsing logic in isolation, taking the file's raw content and
    /// modification date directly rather than reading them from disk - kept
    /// separate from `load(from:)` so it can be unit-tested against arbitrary
    /// payloads without touching the filesystem.
    ///
    /// A missing or unrecognized version field (fields[0]) returns `nil` -
    /// the same "nothing to show" outcome every other malformed line already
    /// gets. Before the version field existed, an incompatible format would
    /// fall through to `State(rawValue: fields[0]) ?? .done`, silently
    /// reporting an unreadable line as a *successful* update; failing closed
    /// here is the whole point of the marker.
    ///
    /// An unrecognized *state* (fields[1]) returns `nil` for the same reason.
    /// The version marker only catches a writer that changed the format; a
    /// newer toolkit that keeps v1 and adds a state token would still land
    /// on `State(rawValue:)`, and defaulting that to `.done` would put a
    /// green tick on a run whose outcome this build cannot read.
    static func parse(raw: String, modified: Date, now: Date = Date()) -> UpdateProgress? {
        let fields = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: "|")
        guard fields.count >= 3, fields[0] == formatVersion else { return nil }

        // No fallback here, unlike `phase` below: a phase this build does not
        // know is only a label it cannot print, while an unreadable state is
        // the difference between "finished" and "failed". Ignoring the line
        // leaves the run unreported; guessing at it reports a result nothing
        // on disk actually claimed.
        guard let state = State(rawValue: fields[1]) else { return nil }

        var progress = UpdateProgress(
            state: state,
            phase: Phase(rawValue: fields[2]) ?? .unknown,
            item: fields.count > 3 ? fields[3] : "",
            index: fields.count > 4 ? Int(fields[4]) : nil,
            total: fields.count > 5 ? Int(fields[5]) : nil,
            bytesDone: fields.count > 6 ? Int64(fields[6]) : nil,
            bytesTotal: fields.count > 7 ? Int64(fields[7]) : nil,
            modified: modified
        )

        if progress.state == .running,
           now.timeIntervalSince(modified) > staleAfter(for: progress.phase) {
            progress.state = .failed
        }

        return progress
    }
}
