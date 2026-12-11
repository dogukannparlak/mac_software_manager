@testable import MacUpdaterGuide
import XCTest

@MainActor
final class QueueControlTests: XCTestCase {

    func testPauseQueueHoldsNewItemsUntilResumed() {
        let controller = ToolkitController(preferences: AppPreferences())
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
}
