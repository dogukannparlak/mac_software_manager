@testable import MacUpdaterGuide
import XCTest

/// End-to-end tests for `ToolkitController.run(script:arguments:)`, exercised
/// through a real `Process`/`Pipe` against a tiny fixture script - the same
/// shape production uses ("run zsh against this script with these args"),
/// not just the pure `ProcessOutcome` decision logic covered separately in
/// ProcessOutcomeTests. This is the direct regression test for the bug this
/// function was rewritten to fix: exit code and stderr used to be discarded
/// entirely.
final class ToolkitRunnerRunTests: XCTestCase {

    /// Writes an executable zsh fixture script with the given body and
    /// returns its URL. Cleaned up by the caller via `addTeardownBlock`.
    private func makeFixture(_ body: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("toolkit-runner-fixture-\(UUID().uuidString).sh")
        let contents = "#!/bin/zsh\n" + body + "\n"
        try contents.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testSuccessfulScriptReportsSucceeded() async throws {
        let fixture = try makeFixture("exit 0")
        let outcome = await ToolkitController.run(script: fixture, arguments: [])
        XCTAssertTrue(outcome.succeeded)
        XCTAssertEqual(outcome.exitCode, 0)
    }

    func testNonZeroExitIsCapturedExactly() async throws {
        let fixture = try makeFixture("exit 3")
        let outcome = await ToolkitController.run(script: fixture, arguments: [])
        XCTAssertFalse(outcome.succeeded)
        XCTAssertEqual(outcome.exitCode, 3)
    }

    func testStderrIsCaptured() async throws {
        let fixture = try makeFixture(#"echo "boom" >&2; exit 1"#)
        let outcome = await ToolkitController.run(script: fixture, arguments: [])
        XCTAssertFalse(outcome.succeeded)
        XCTAssertEqual(outcome.stderr, "boom")
    }

    func testStdoutIsNotMixedIntoTheOutcome() async throws {
        // standardOutput is intentionally discarded (nulled) - stdout noise
        // from a script must never leak into the failure summary.
        let fixture = try makeFixture(#"echo "this goes to stdout, not stderr"; exit 0"#)
        let outcome = await ToolkitController.run(script: fixture, arguments: [])
        XCTAssertTrue(outcome.succeeded)
        XCTAssertEqual(outcome.stderr, "")
    }

    func testArgumentsAreForwardedToTheScript() async throws {
        let fixture = try makeFixture(#"[[ "$1" == "hello" && "$2" == "world" ]] || { echo "args mismatch: $*" >&2; exit 1; }"#)
        let outcome = await ToolkitController.run(script: fixture, arguments: ["hello", "world"])
        XCTAssertTrue(outcome.succeeded, outcome.stderr)
    }

    func testStderrBiggerThanThePipeBufferDoesNotHangTheRun() throws {
        // A pipe holds 64 KB. A process that writes more than that into one
        // nobody is reading blocks in write() and never exits, so a reader
        // that only starts in terminationHandler never starts - the run hangs
        // for good. Kept synchronous with an explicit timeout so that hang
        // fails this test instead of stalling the whole suite.
        let fixture = try makeFixture(#"""
        for i in {1..4000}; do
          print -u2 "line $i: xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
        done
        print -u2 "LAST-LINE-OF-STDERR"
        exit 7
        """#)

        let finished = expectation(description: "run(script:arguments:) returns")
        Task {
            let outcome = await ToolkitController.run(script: fixture, arguments: [])
            XCTAssertEqual(outcome.exitCode, 7)
            // The tail is the part worth keeping: it is where a failing run
            // says what actually went wrong.
            XCTAssertTrue(
                outcome.stderr.hasSuffix("LAST-LINE-OF-STDERR"),
                "last line of stderr missing, got: ...\(outcome.stderr.suffix(120))"
            )
            // ~280 KB was printed; only a bounded tail of it is kept, so one
            // chatty script cannot balloon the app's memory or the banner.
            XCTAssertLessThan(outcome.stderr.utf8.count, 64 * 1024)
            finished.fulfill()
        }
        wait(for: [finished], timeout: 60)
    }

    func testMissingScriptIsReportedAsFailureNotACrash() async throws {
        // run() must catch process.run() throwing (e.g. file does not exist)
        // and still return a ProcessOutcome, never let the error propagate
        // uncaught - a launch failure is exactly the "silent failure" class
        // of bug this rewrite targets.
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("does-not-exist-\(UUID().uuidString).sh")
        let outcome = await ToolkitController.run(script: missing, arguments: [])
        XCTAssertFalse(outcome.succeeded)
        XCTAssertFalse(outcome.summary.isEmpty)
    }

    @MainActor
    func testCancelledMigrationScanReleasesTheSlotAndDoesNotClearItsReplacement() async throws {
        let script = try makeFixture("exec sleep 15")
        let toolkit = ToolkitController(preferences: AppPreferences())
        toolkit.scriptURL = script

        toolkit.scanMigration()
        let cancelled = try XCTUnwrap(toolkit.bulkProcess)
        XCTAssertTrue(toolkit.isScanningMigration)
        toolkit.cancelUpdate()
        XCTAssertFalse(toolkit.isScanningMigration)
        XCTAssertNil(toolkit.bulkProcess)
        XCTAssertEqual(toolkit.progress?.phase, .cancelled)

        toolkit.scanMigration()
        defer { toolkit.cancelUpdate() }
        let replacement = try XCTUnwrap(toolkit.bulkProcess)
        for _ in 0..<30 where cancelled.isRunning {
            try await Task.sleep(for: .milliseconds(20))
        }
        // The Process exit handler dispatches to the main actor.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(cancelled.isRunning)
        XCTAssertTrue(toolkit.bulkProcess === replacement)
        XCTAssertTrue(toolkit.isScanningMigration)
    }

    @MainActor
    func testTerminalToolRemainsInFlightAfterTheLauncherReturns() async throws {
        let script = try makeFixture(#"print -r -- "$*" >> "$0.launches""#)
        let log = script.appendingPathExtension("launches")
        addTeardownBlock { try? FileManager.default.removeItem(at: log) }
        let toolkit = ToolkitController(preferences: AppPreferences())
        toolkit.scriptURL = script
        let package = OtherPackage(source: .npm, name: "example", version: "1", location: nil, latestVersion: "2")

        toolkit.launchTerminalRun(script: script, arguments: ["update_tool", "npm", "example"], toolID: package.id)
        defer { toolkit.stopProgressWatch() }
        toolkit.updateTool(package)
        for _ in 0..<30 where !FileManager.default.fileExists(atPath: log.path) {
            try await Task.sleep(for: .milliseconds(20))
        }
        toolkit.updateTool(package)
        try await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(try String(contentsOf: log, encoding: .utf8), "update_tool npm example\n")
        XCTAssertTrue(toolkit.updatingOtherPackageIDs.contains(package.id))
        toolkit.stopProgressWatch()
        XCTAssertFalse(toolkit.updatingOtherPackageIDs.contains(package.id))
    }

    @MainActor
    func testDirectUpdateLeavesAnAlreadyQueuedToolWaiting() async {
        let toolkit = ToolkitController(preferences: AppPreferences())
        toolkit.scriptURL = nil
        let package = OtherPackage(source: .npm, name: "example", version: "1", location: nil, latestVersion: "2")
        toolkit.queuedOtherPackages = [package]

        toolkit.updateTool(package)

        XCTAssertEqual(toolkit.queuedOtherPackages, [package])
        XCTAssertTrue(toolkit.updatingOtherPackageIDs.isEmpty)
        XCTAssertNil(toolkit.lastFailure)
    }

    @MainActor
    func testCanUpdateEverythingRespectsRunModeAndUpdatability() {
        let prefs = AppPreferences()
        let toolkit = ToolkitController(preferences: prefs)
        toolkit.snapshot = UpdateSnapshot()
        let npmUpdate = OtherPackage(source: .npm, name: "eslint", version: "8.0", location: nil, latestVersion: "9.0")
        let pkgUpdate = OtherPackage(source: .pkg, name: "driver", version: "1.0", location: nil, latestVersion: "2.0")

        prefs.runUpdatesInTerminal = false
        XCTAssertTrue(toolkit.canUpdateEverything(otherPackages: [npmUpdate]))
        XCTAssertFalse(toolkit.canUpdateEverything(otherPackages: [pkgUpdate]))

        prefs.runUpdatesInTerminal = true
        XCTAssertFalse(toolkit.canUpdateEverything(otherPackages: [npmUpdate]))
    }

    @MainActor
    func testCancelQueuedItemRemovesItFromQueueAndClearsStatus() {
        let toolkit = ToolkitController(preferences: AppPreferences())
        let item = UpdateItem(
            id: "brew:jq",
            source: .formula,
            name: "jq",
            currentVersion: "1.6",
            newVersion: "1.7",
            link: nil
        )
        toolkit.itemStatuses[item.id] = .queued
        toolkit.queuedItemIDs = [item.id]
        toolkit.queuedLaunchers[item.id] = { }

        XCTAssertTrue(toolkit.canCancelItem(item.id))
        toolkit.cancelItemUpdate(item.id)

        XCTAssertTrue(toolkit.queuedItemIDs.isEmpty)
        XCTAssertNil(toolkit.queuedLaunchers[item.id])
        XCTAssertNil(toolkit.itemStatuses[item.id])
    }
}
