import XCTest

/// Opt-in real Photos/Contacts UI tests. Never launch with -UITesting.
final class RealSystemIntegrationUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        guard ProcessInfo.processInfo.environment["R5_ENABLE_SYSTEM_INTEGRATION"] == "1" else {
            throw XCTSkip("Opt in with Tools/prepare_r5_system_tests.py on the dedicated simulator")
        }
        app = XCUIApplication()
        app.launchArguments = ["-AppleInterfaceStyle", "Light"]
    }

    func testRealPhotoImportAndFirstContactsPermissionCreateThenUpdate() {
        app.launchArguments.append("-ResetUITestStore")
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        app.buttons["core.tab.capture"].tap()
        app.buttons["core.capture.album"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 8))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 5))
        app.buttons["core.capture.close"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'core.cards.savedCard.'")).firstMatch.exists)
        app.buttons["core.tab.capture"].tap()
        app.buttons["core.capture.album"].tap()
        let photo = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        screenshot("R5-real-photo-picker")
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(element("screen.cropEditor").waitForExistence(timeout: 10))
        let whole = app.buttons["core.crop.keepWhole"]
        XCTAssertTrue(whole.waitForExistence(timeout: 5))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: whole)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 15), .completed)
        app.buttons["core.crop.reselect"].tap()
        let replacement = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(replacement.waitForExistence(timeout: 10))
        replacement.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let pickerClosed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: replacement)
        XCTAssertEqual(XCTWaiter.wait(for: [pickerClosed], timeout: 10), .completed)
        let replacementReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: whole)
        XCTAssertEqual(XCTWaiter.wait(for: [replacementReady], timeout: 15), .completed)
        whole.tap()
        app.buttons["core.crop.previewButton"].tap()
        XCTAssertTrue(app.buttons["core.crop.confirm"].waitForExistence(timeout: 8))
        app.buttons["core.crop.confirm"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 30))
        XCTAssertEqual(app.textFields["core.review.field.姓名"].value as? String, "Morgan Reed")
        screenshot("R5-real-vision-review")
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 8))
        app.buttons["core.result.contacts"].tap()
        allowContactsThroughSystemPrompt()
        let created = app.alerts["已存入系统通讯录"]
        XCTAssertTrue(created.waitForExistence(timeout: 10))
        created.buttons["完成"].tap()
        app.buttons["core.result.detail"].tap()
        app.buttons["core.detail.edit"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
        let name = app.textFields["core.review.field.姓名"]
        app.buttons["清空姓名"].tap()
        name.tap(); name.typeText("Morgan Reed R5 Verified")
        app.buttons["core.review.keyboardDone"].tap()
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 8))
        app.buttons["core.result.detail"].tap()
        app.buttons["core.detail.contacts"].tap()
        let updated = app.alerts["已更新系统通讯录"]
        XCTAssertTrue(updated.waitForExistence(timeout: 10))
        screenshot("R5-real-contacts-updated")
        updated.buttons["完成"].tap()
        app.terminate()
        app.launchArguments = ["-AppleInterfaceStyle", "Light"]
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'core.cards.savedCard.'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
        XCTAssertTrue(app.staticTexts["Morgan Reed R5 Verified"].waitForExistence(timeout: 5))
        screenshot("R5-real-flow-restarted")
    }

    func testDeniedRealExportCanCancelAndKeepTheCard() {
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'core.cards.savedCard.'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
        app.buttons["core.detail.contacts"].tap()
        let denied = app.alerts["无法访问通讯录"]
        XCTAssertTrue(denied.waitForExistence(timeout: 8))
        screenshot("R5-real-contacts-denied")
        denied.buttons["取消"].tap()
        XCTAssertTrue(element("screen.detail").exists)
        XCTAssertTrue(app.staticTexts["Morgan Reed R5 Verified"].exists)
    }

    func testLatestRealPhotoFormatCanBeImportedAndSaved() {
        app.launchArguments.append("-ResetUITestStore")
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        app.buttons["core.tab.capture"].tap()
        app.buttons["core.capture.album"].tap()
        let photo = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(element("screen.cropEditor").waitForExistence(timeout: 10))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: app.buttons["core.crop.previewButton"])
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed)
        app.buttons["core.crop.keepWhole"].tap()
        app.buttons["core.crop.previewButton"].tap()
        XCTAssertTrue(app.buttons["core.crop.confirm"].waitForExistence(timeout: 8))
        app.buttons["core.crop.confirm"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 30))
        XCTAssertEqual(app.textFields["core.review.field.姓名"].value as? String, "Morgan Reed")
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 8))
        screenshot("R5-real-format-saved")
    }

    func testLimitedSystemSelectionCanUpdateTheChosenContact() {
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'core.cards.savedCard.'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
        app.buttons["core.detail.contacts"].tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let next = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Continue", "继续"])).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 8)); next.tap()
        let select = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Select Contacts", "Select Contacts…", "选择联系人"])).firstMatch
        XCTAssertTrue(select.waitForExistence(timeout: 8)); select.tap()
        let fixture = springboard.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Morgan Reed R5 Verified")).firstMatch
        XCTAssertTrue(fixture.waitForExistence(timeout: 8))
        fixture.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let share = springboard.buttons.matching(NSPredicate(format: "label IN %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", ["Done", "完成", "Continue", "继续"], "共享", "Share")).firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 8))
        let attachment = XCTAttachment(screenshot: springboard.screenshot())
        attachment.name = "R5-real-limited-selection"; attachment.lifetime = .keepAlways; add(attachment)
        share.tap()
        let updated = app.alerts["已更新系统通讯录"]
        if !updated.waitForExistence(timeout: 3) {
            let confirm = springboard.buttons.matching(NSPredicate(format: "label IN %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", ["允许所选联系人", "Allow Selected Contacts"], "共享", "Share")).firstMatch
            XCTAssertTrue(confirm.waitForExistence(timeout: 8))
            confirm.tap()
        }
        XCTAssertTrue(updated.waitForExistence(timeout: 10))
        screenshot("R5-real-limited-updated")
        updated.buttons["完成"].tap()
    }

    private func allowContactsThroughSystemPrompt() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<4 {
            if app.alerts["已存入系统通讯录"].exists { return }
            let full = springboard.buttons.matching(NSPredicate(format: "label IN %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", ["Allow Full Access", "Allow Access to All Contacts", "允许完全访问", "允许访问所有联系人"], "共享所有", "Share All")).firstMatch
            if full.waitForExistence(timeout: 4) {
                let attachment = XCTAttachment(screenshot: springboard.screenshot())
                attachment.name = "R5-real-contacts-permission"; attachment.lifetime = .keepAlways; add(attachment)
                full.tap(); continue
            }
            let next = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Continue", "Allow", "OK", "继续", "允许", "好"])).firstMatch
            guard next.waitForExistence(timeout: 2) else {
                XCTFail("Expected the actual system Contacts permission prompt"); return
            }
            next.tap()
        }
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
