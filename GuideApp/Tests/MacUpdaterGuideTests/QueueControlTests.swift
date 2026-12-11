@testable import MacUpdaterGuide
import XCTest

@MainActor
final class QueueControlTests: XCTestCase {

    func testPauseQueueHoldsNewItemsUntilResumed() {
        let controller = ToolkitController(preferences: AppPreferences())
        // Isolate from any live run's shared progress file on the developer's Mac.
        controller.progress = nil
        let item = UpdateItem(
            id: "cask:raycast",
            source: .cask,
            name: "Raycast",
            currentVersion: "1.0",
            newVersion: "1.1",
            link: nil
        )
        var launched = false

        controller.pauseQueue()
        XCTAssertTrue(controller.isQueuePaused)

        controller.startOrQueue(item) {
            launched = true
        }
        XCTAssertFalse(launched)
        XCTAssertEqual(controller.itemStatuses[item.id], .queued)
        XCTAssertTrue(controller.hasQueuedWork)
        XCTAssertEqual(controller.totalQueuedCount, 1)

        controller.resumeQueue()
        XCTAssertFalse(controller.isQueuePaused)
        XCTAssertTrue(launched)
        XCTAssertEqual(controller.itemStatuses[item.id], .updating)
        XCTAssertFalse(controller.hasQueuedWork)
        controller.endFractionSimulation(for: item.id)
    }

    func testSourceScanStatusParsesHealthyFailedAndDetailPayloads() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let healthy = SourceScanStatus.parse(source: .homebrew, failureLine: nil, fileModified: now)
        XCTAssertFalse(healthy.failed)
        XCTAssertEqual(healthy.lastChecked, now)
        XCTAssertNil(healthy.errorDetail)

        let failedWithLastGood = SourceScanStatus.parse(
            source: .appStore,
            failureLine: "1700000000|mas timed out",
            fileModified: Date(timeIntervalSince1970: 1_700_001_000)
        )
        XCTAssertTrue(failedWithLastGood.failed)
        XCTAssertEqual(failedWithLastGood.lastChecked, now)
        XCTAssertEqual(failedWithLastGood.errorDetail, "mas timed out")

        let neverSucceeded = SourceScanStatus.parse(source: .directApps, failureLine: "0", fileModified: nil)
        XCTAssertTrue(neverSucceeded.failed)
        XCTAssertNil(neverSucceeded.lastChecked)
        XCTAssertNil(neverSucceeded.errorDetail)
    }

    func testConflictingAppPathExtractsHomebrewConflictPath() {
        let stderr = "Error: It seems there is already an App at '/Applications/Visual Studio Code.app'."
        XCTAssertEqual(
            ToolkitController.ActionFailure.Reason.conflictingAppPath(in: stderr),
            "/Applications/Visual Studio Code.app"
        )
        XCTAssertNil(
            ToolkitController.ActionFailure.Reason.conflictingAppPath(in: "Error: Failure while executing brew")
        )
    }

    func testSnoozedVersionListHidesOnlyMatchingVersion() {
        let list = SnoozedVersionList.parse(text: "cask|raycast|1.80.0|Raycast\nmas|497799835|16.0|Xcode\n")
        XCTAssertTrue(list.isSnoozed(type: "cask", id: "raycast", version: "1.80.0"))
        XCTAssertFalse(list.isSnoozed(type: "cask", id: "raycast", version: "1.81.0"))
        XCTAssertTrue(list.isSnoozed(type: "mas", id: "497799835", version: "16.0"))
        XCTAssertFalse(list.isSnoozed(type: "mas", id: "497799835", version: "16.1"))
    }

    func testUpdateExecutionPlanSplitsUpdatableSkippedAndPrivilegeHint() {
        let cask = UpdateItem(
            id: "cask:raycast",
            source: .cask,
            name: "raycast",
            currentVersion: "1.0",
            newVersion: "1.1",
            link: nil
        )
        let manual = UpdateItem(
            id: "manual:123",
            source: .manual,
            name: "Pages",
            currentVersion: "14.0",
            newVersion: "14.1",
            link: nil
        )
        let plan = UpdateExecutionPlan.build(items: [cask, manual])
        XCTAssertEqual(plan.updatableItems, [cask])
        XCTAssertEqual(plan.skippedItems, [manual])
        XCTAssertEqual(plan.totalToUpdate, 1)
        XCTAssertTrue(plan.mayRequirePrivilege)
    }

    func testFailedMigrateProgressUsesFailedTitleAndCanBeDismissed() {
        let failed = UpdateProgress(state: .failed, phase: .migrate, item: "Steam", index: nil, total: nil)
        XCTAssertEqual(failed.title(for: .turkish), "Homebrew'e taşınamadı")
        XCTAssertEqual(failed.title(for: .english), "Could not move to Homebrew")

        let controller = ToolkitController(preferences: AppPreferences())
        controller.progress = failed
        controller.dismissProgress()
        XCTAssertNil(controller.progress)
    }

    func testAllSystemPermissionsProvideSystemSettingsDeepLinks() {
        for permission in SystemPermission.allCases {
            XCTAssertNotNil(permission.settingsURL)
            XCTAssertEqual(permission.settingsURL?.scheme, "x-apple.systempreferences")
        }
    }
}
