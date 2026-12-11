@testable import MacUpdaterGuide
import XCTest

final class UpdateHistoryAndSettingsTests: XCTestCase {

    func testUpdateHistoryParsesStandardMigrationAndOtherSourceRows() {
        let raw = """
        1755400100|brew|jq|1.6|1.7|jq|ok|
        1755400200|migrate|Docker|4.0|4.1|docker-desktop|ok|
        1755400300|npm|typescript|5.4|5.5|typescript|fail|command-failed
        1755400400|cask|old-app|1.0|2.0|old-app|fail|cask-rename-failed
        1755400050|mas|Xcode|15.0|15.1
        bad|line
        """

        let history = UpdateHistory.parse(raw: raw)
        XCTAssertEqual(history.entries.count, 5)

        // Newest first
        XCTAssertEqual(history.entries[0].name, "old-app")
        XCTAssertFalse(history.entries[0].succeeded)
        XCTAssertEqual(history.entries[0].reason, .caskRenameFailed)

        XCTAssertEqual(history.entries[1].name, "typescript")
        XCTAssertEqual(history.entries[1].otherSource, .npm)
        XCTAssertEqual(history.entries[1].link?.absoluteString, "https://www.npmjs.com/package/typescript")

        XCTAssertEqual(history.entries[2].name, "Docker")
        XCTAssertTrue(history.entries[2].isMigration)
        XCTAssertEqual(history.entries[2].link?.absoluteString, "https://formulae.brew.sh/cask/docker-desktop")

        // Legacy 5-field row defaults to succeeded with .none reason
        XCTAssertEqual(history.entries[4].name, "Xcode")
        XCTAssertTrue(history.entries[4].succeeded)
        XCTAssertEqual(history.entries[4].reason, .none)
    }

    func testUpdateSnapshotEmptyStateTransitions() {
        let neverChecked = UpdateSnapshot(items: [], lastCheck: nil, hasQueryFailures: false)
        XCTAssertFalse(neverChecked.isVerified)
        XCTAssertEqual(neverChecked.emptyStateTitle, UIStrings.neverChecked)

        let queryFailed = UpdateSnapshot(items: [], lastCheck: Date(), hasQueryFailures: true)
        XCTAssertFalse(queryFailed.isVerified)
        XCTAssertEqual(queryFailed.emptyStateTitle, UIStrings.updateQueryFailed)

        let verifiedClean = UpdateSnapshot(items: [], lastCheck: Date(), hasQueryFailures: false)
        XCTAssertTrue(verifiedClean.isVerified)
        XCTAssertEqual(verifiedClean.emptyStateTitle, UIStrings.everythingUpToDate)
    }

    func testToolkitSettingsAppliesValuesCleanly() {
        let settings = ToolkitSettings()
        settings.apply(key: "MAS_ENABLED", value: "0")
        settings.apply(key: "CLEANUP_ENABLED", value: "0")
        settings.apply(key: "AUTO_INSTALL_APPS", value: "1")
        settings.apply(key: "OTHER_SOURCES_ENABLED", value: "0")
        settings.apply(key: "OTHER_SOURCES_LIST", value: "npm,cargo")

        XCTAssertFalse(settings.masEnabled)
        XCTAssertFalse(settings.cleanupEnabled)
        XCTAssertTrue(settings.autoInstallApps)
        XCTAssertFalse(settings.otherSourcesEnabled)
        XCTAssertEqual(settings.otherSourceList, [.npm, .cargo])
    }
}
