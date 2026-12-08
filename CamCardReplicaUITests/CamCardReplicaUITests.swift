import XCTest

final class CamCardReplicaUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-UITesting", "-ResetUITestStore", "-AppleInterfaceStyle", "Light"]
        app.launch()
    }

    func testGuestTabsAndOptionalLoginCanBeCancelledOrCompleted() {
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 5))
        XCTAssertFalse(element("screen.login").exists)
        attachCropScreenshot("R4-guest-cards")
        app.buttons["core.tab.profile"].tap()
        app.buttons["core.profile.login"].tap()
        XCTAssertTrue(element("screen.login").waitForExistence(timeout: 3))
        attachCropScreenshot("R4-optional-login")

        app.buttons["core.login.submit"].tap()
        XCTAssertTrue(app.alerts["请先同意协议"].waitForExistence(timeout: 2))
        app.alerts.buttons["知道了"].tap()

        app.buttons["core.login.back"].tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 3))
        attachCropScreenshot("R4-guest-profile")
        app.buttons["core.profile.login"].tap()
        XCTAssertEqual(app.buttons["core.login.agreement"].value as? String, "未同意")
        app.buttons["placeholder.login.agreement.privacy"].tap()
        XCTAssertTrue(element("placeholder.sheet").waitForExistence(timeout: 3))
        app.buttons["placeholder.close"].tap()
        XCTAssertTrue(element("screen.login").waitForExistence(timeout: 3))
        app.buttons["core.login.agreement"].tap()
        app.buttons["core.login.submit"].tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 3))
        XCTAssertFalse(element("screen.login").exists)

        app.buttons["core.tab.cards"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 2))

        app.buttons["core.tab.enterprise"].tap()
        XCTAssertTrue(element("screen.enterprise").waitForExistence(timeout: 2))

        app.buttons["core.tab.profile"].tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 2))

        app.buttons["core.tab.home"].tap()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 2))
        attachCropScreenshot("R4-home")
    }

    func testCaptureReviewResultAndDetailFlow() {
        openHomeAsGuest()

        app.buttons["core.tab.capture"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))

        captureFixtureAndConfirm()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))

        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 3))

        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
    }

    func testDetailDisplaysEverySavedContactField() {
        openHomeAsGuest()

        app.buttons["core.tab.capture"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))
        captureFixtureAndConfirm()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))

        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["远山创意工作室"].waitForExistence(timeout: 2))

        for value in [
            "+86 138 0000 0000",
            "021-5555-0102",
            "021-5555-0103",
            "demo@example.com",
            "www.example.com",
            "示例市创新路 88 号"
        ] {
            let field = app.staticTexts[value]
            reveal(field)
            XCTAssertTrue(field.exists, "详情页应显示已保存字段：\(value)")
        }
    }

    func testPlaceholderFeedbackCanBeClosed() {
        openHomeAsGuest()

        app.buttons["placeholder.home.messages"].tap()
        XCTAssertTrue(element("placeholder.sheet").waitForExistence(timeout: 3))

        app.buttons["placeholder.close"].tap()
        XCTAssertFalse(element("placeholder.sheet").waitForExistence(timeout: 1))
    }

    func testEmptySearchKeyboardAndCardsTabStateAreStable() {
        openHomeAsGuest()
        app.buttons["core.tab.cards"].tap()

        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))
        XCTAssertTrue(element("core.cards.empty").waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["core.cards.demoDetail"].exists)

        let search = app.textFields["core.cards.search"]
        search.tap()
        search.typeText("不存在的名片")
        XCTAssertTrue(element("core.cards.noSearchResults").waitForExistence(timeout: 2))
        search.typeText("\n")
        XCTAssertFalse(app.keyboards.firstMatch.waitForExistence(timeout: 1))

        app.buttons["core.cards.clearSearch"].tap()
        app.buttons["core.cards.add"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))
        app.buttons["core.capture.close"].tap()

        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["core.tab.cards"].value as? String, "已选中")

        app.buttons["core.cards.groups"].tap()
        XCTAssertTrue(element("screen.groups").waitForExistence(timeout: 2))
        app.buttons["core.groups.back"].tap()
        XCTAssertTrue(element("screen.cards").exists)
        XCTAssertEqual(app.buttons["core.tab.cards"].value as? String, "已选中")
    }

    func testSavedCardCanBeAssignedToACreatedGroupAndOpenedFromIt() {
        openHomeAsGuest()
        app.buttons["core.tab.capture"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))
        captureFixtureAndConfirm()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))

        app.buttons["core.result.group"].tap()
        XCTAssertTrue(element("screen.groupAssignment").waitForExistence(timeout: 3))
        app.buttons["core.groupAssignment.new"].tap()
        let nameField = app.alerts["新建分组"].textFields.firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 2))
        nameField.typeText("课程同学")
        app.alerts["新建分组"].buttons.matching(identifier: "core.groupAssignment.create").firstMatch.tap()
        app.buttons["core.groupAssignment.done"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 3))

        app.buttons["core.result.returnCards"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))
        app.buttons["core.cards.groups"].tap()
        XCTAssertTrue(element("screen.groups").waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["课程同学(1)"].waitForExistence(timeout: 2))
        app.staticTexts["课程同学(1)"].tap()
        XCTAssertTrue(element("screen.groupCards").waitForExistence(timeout: 3))
        XCTAssertTrue(groupedCardButton.waitForExistence(timeout: 2))
        groupedCardButton.tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["课程同学"].waitForExistence(timeout: 2))

        let groupRow = element("core.detail.group")
        XCTAssertTrue(groupRow.waitForExistence(timeout: 2))
        groupRow.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(element("screen.groupAssignment").waitForExistence(timeout: 3))
    }

    func testSavedCardCanCreateAndThenUpdateASystemContact() {
        openHomeAsGuest()
        app.buttons["core.tab.capture"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))
        captureFixtureAndConfirm()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))

        app.buttons["core.result.contacts"].tap()
        let createdAlert = app.alerts["已存入系统通讯录"]
        XCTAssertTrue(createdAlert.waitForExistence(timeout: 3))
        createdAlert.buttons.matching(identifier: "完成").firstMatch.tap()

        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        app.buttons["core.detail.contacts"].tap()
        let updatedAlert = app.alerts["已更新系统通讯录"]
        XCTAssertTrue(updatedAlert.waitForExistence(timeout: 3))
        updatedAlert.buttons.matching(identifier: "完成").firstMatch.tap()
        XCTAssertTrue(element("screen.detail").exists)
    }

    func testSavedCardPersistsCanBeSearchedEditedAndDeleted() {
        openHomeAsGuest()
        app.buttons["core.tab.capture"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))
        captureFixtureAndConfirm()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.returnCards"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["core.cards.demoDetail"].exists)
        XCTAssertTrue(app.staticTexts["产品设计师"].exists)
        XCTAssertFalse(app.staticTexts["+86 138 0000 0000"].exists)

        app.terminate()
        app.launchArguments = ["-UITesting", "-AppleInterfaceStyle", "Light"]
        app.launch()
        openHomeAsGuest()
        app.buttons["core.tab.cards"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))

        let search = app.textFields["core.cards.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 2))
        search.tap()
        search.typeText("demo@example.com")
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 3))
        savedCardButton.tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))

        app.buttons["core.detail.edit"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
        let nameField = app.textFields["core.review.field.姓名"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 2))
        nameField.tap()
        nameField.typeText(" 已编辑")
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.returnCards"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))

        app.buttons["core.cards.clearSearch"].tap()
        let editedSearch = app.textFields["core.cards.search"]
        editedSearch.tap()
        editedSearch.typeText("已编辑")
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 3))
        savedCardButton.tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))

        app.buttons["core.detail.moreMenu"].tap()
        XCTAssertTrue(app.buttons["删除名片"].waitForExistence(timeout: 2))
        app.buttons["删除名片"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))
        XCTAssertFalse(savedCardButton.exists)
    }

    func testGuestCanReachCardHolderWithoutLogin() {
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 5))
        XCTAssertTrue(element("core.cards.empty").exists)
        XCTAssertEqual(app.buttons["core.tab.cards"].value as? String, "已选中")
        XCTAssertFalse(element("screen.login").exists)
        app.buttons["core.tab.capture"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))
        app.buttons["core.capture.close"].tap()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 3))
    }

    func testNormalColdLaunchAndRestartReachEmptyCardsWithoutLogin() {
        app.terminate()
        // No -UITesting: use the production launch screen and routing.
        app.launchArguments = ["-ResetUITestStore", "-AppleInterfaceStyle", "Light"]
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        XCTAssertTrue(element("core.cards.empty").exists)
        XCTAssertFalse(element("screen.login").exists)
        app.buttons["core.tab.profile"].tap()
        app.buttons["core.profile.login"].tap()
        XCTAssertTrue(element("screen.login").waitForExistence(timeout: 3))
        app.terminate()
        app.launchArguments = ["-AppleInterfaceStyle", "Light"]
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["core.tab.cards"].value as? String, "已选中")
        XCTAssertFalse(element("screen.login").exists)
        XCTAssertTrue(element("core.cards.empty").exists)
        attachCropScreenshot("R4-normal-cold-start")
    }

    func testGuestRecordSurvivesOptionalLoginAndNormalColdRestart() {
        openReviewForKnownGap()
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        // Existing export UI tests also now enter as guests. This remains the
        // explicit Contacts substitute, not a claim of real system writes.
        app.buttons["core.result.contacts"].tap()
        let notice = app.alerts["已存入系统通讯录"]
        XCTAssertTrue(notice.waitForExistence(timeout: 3))
        notice.buttons["完成"].tap()
        app.buttons["core.result.returnCards"].tap()
        app.buttons["core.tab.profile"].tap()
        app.buttons["core.profile.login"].tap()
        XCTAssertTrue(element("screen.login").waitForExistence(timeout: 3))
        app.buttons["core.login.back"].tap()
        app.buttons["core.profile.login"].tap()
        app.buttons["core.login.agreement"].tap()
        app.buttons["core.login.submit"].tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 3))
        app.terminate()
        app.launchArguments = ["-AppleInterfaceStyle", "Light"]
        app.launch()
        XCTAssertTrue(element("screen.cards").waitForExistence(timeout: 8))
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 5))
        let search = app.textFields["core.cards.search"]
        search.tap()
        search.typeText("demo@example.com")
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 3))
        search.typeText("\n")
        savedCardButton.tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["示例用户"].exists)
        attachCropScreenshot("R4-restored-guest-card")
        app.buttons["core.detail.imagePreview"].tap()
        XCTAssertTrue(app.images["core.image.content"].waitForExistence(timeout: 5))
    }

    func testReviewCanAddAndPersistSecondPhoneAndEmail() {
        openReviewForKnownGap()
        let phones = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", "core.review.phone.value."))
        let addPhone = app.buttons["core.review.add.phone"]
        reveal(addPhone)
        let previousPhoneCount = phones.count
        addPhone.tap()
        XCTAssertEqual(phones.count, previousPhoneCount + 1)
        let secondPhone = phones.element(boundBy: previousPhoneCount)
        reveal(secondPhone)
        secondPhone.tap()
        secondPhone.typeText("13800004402")
        app.buttons["core.review.keyboardDone"].tap()

        let addEmail = app.buttons["core.review.add.email"]
        reveal(addEmail)
        addEmail.tap()
        let emails = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", "core.review.email.value."))
        let secondEmail = emails.element(boundBy: emails.count - 1)
        reveal(secondEmail)
        secondEmail.tap()
        secondEmail.typeText("second@example.com")
        app.buttons["core.review.keyboardDone"].tap()
        let reviewImage = XCTAttachment(screenshot: app.screenshot())
        reviewImage.name = "R1-multiple-contact-review"
        reviewImage.lifetime = .keepAlways
        add(reviewImage)
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        for value in ["13800004402", "second@example.com"] {
            let field = app.staticTexts[value]
            reveal(field)
            XCTAssertTrue(field.exists)
        }
        let detailImage = XCTAttachment(screenshot: app.screenshot())
        detailImage.name = "R1-multiple-contact-detail"
        detailImage.lifetime = .keepAlways
        add(detailImage)
        app.terminate()
        app.launchArguments = ["-UITesting", "-AppleInterfaceStyle", "Light"]
        app.launch()
        openHomeAsGuest()
        app.buttons["core.tab.cards"].tap()
        let search = app.textFields["core.cards.search"]
        search.tap()
        search.typeText("138-0000-4402")
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 3))
        savedCardButton.tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        let restored = app.staticTexts["second@example.com"]
        reveal(restored)
        XCTAssertTrue(restored.exists)
    }

    func testReviewOpensManualCropEditor() {
        openReviewForKnownGap()
        app.buttons["core.review.perspectiveCorrection"].tap()
        XCTAssertTrue(element("screen.cropEditor").waitForExistence(timeout: 3))
        app.buttons["core.crop.cancel"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
    }

    func testContactRowsCanChangeTypeMoveDeleteAndCancel() {
        openReviewForKnownGap()
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        app.buttons["core.detail.edit"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
        let phones = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", "core.review.phone.value."))
        let count = phones.count
        let add = app.buttons["core.review.add.phone"]
        reveal(add)
        add.tap()
        let row = phones.element(boundBy: count)
        reveal(row)
        row.tap()
        row.typeText("13800009999")
        let rowID = row.identifier.replacingOccurrences(of: "core.review.phone.value.", with: "")
        app.buttons["core.review.keyboardDone"].tap()
        let type = app.buttons["core.review.phone.type.\(rowID)"]
        reveal(type)
        type.tap()
        app.buttons["其他电话"].tap()
        XCTAssertEqual(app.textFields["core.review.phone.value.\(rowID)"].label, "其他电话")
        let options = app.buttons["core.review.phone.options.\(rowID)"]
        options.tap()
        app.buttons["上移"].tap()
        XCTAssertEqual(phones.element(boundBy: count - 1).identifier, "core.review.phone.value.\(rowID)")
        options.tap()
        app.buttons["删除"].tap()
        XCTAssertFalse(app.textFields["core.review.phone.value.\(rowID)"].exists)
        XCTAssertEqual(phones.count, count)

        let addEmail = app.buttons["core.review.add.email"]
        reveal(addEmail)
        addEmail.tap()
        let emails = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", "core.review.email.value."))
        let email = emails.element(boundBy: emails.count - 1)
        reveal(email)
        email.tap()
        email.typeText("discarded@example.com")
        app.buttons["core.review.keyboardDone"].tap()
        app.buttons["core.review.back"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        app.buttons["core.detail.edit"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
        reveal(app.buttons["core.review.add.email"])
        XCTAssertEqual(emails.count, 1)
        XCTAssertFalse(app.textFields.matching(NSPredicate(format: "value == %@", "discarded@example.com")).firstMatch.exists)
    }

    func testCropDragPreviewCanKeepOrReplaceEditedFields() {
        openReviewForKnownGap()
        let name = app.textFields["core.review.field.姓名"]
        reveal(name)
        name.tap()
        name.typeText(" 手工")
        app.buttons["core.review.keyboardDone"].tap()
        openCropFromReview()
        let corner = element("core.crop.corner.0")
        attachCropScreenshot("R2-editor-ready")
        XCTAssertTrue(corner.waitForExistence(timeout: 5))
        let initialCorner = corner.frame
        let start = corner.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 24, dy: 18)))
        XCTAssertGreaterThan(corner.frame.midX - initialCorner.midX, 10)
        XCTAssertGreaterThan(corner.frame.midY - initialCorner.midY, 8)
        attachCropScreenshot("R2-adjust-corners")
        app.buttons["core.crop.previewButton"].tap()
        XCTAssertTrue(element("core.crop.preview").waitForExistence(timeout: 5))
        attachCropScreenshot("R2-corrected-preview")
        app.buttons["core.crop.confirm"].tap()
        XCTAssertTrue(element("core.crop.comparison").waitForExistence(timeout: 5))
        attachCropScreenshot("R2-field-comparison")
        app.buttons["core.crop.keepFields"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
        reveal(name)
        XCTAssertTrue((name.value as? String)?.contains("手工") == true)
        openCropFromReview()
        app.buttons["core.crop.cancel"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
        reveal(name)
        XCTAssertTrue((name.value as? String)?.contains("手工") == true)
        openCropFromReview()
        app.buttons["core.crop.previewButton"].tap()
        XCTAssertTrue(element("core.crop.confirm").waitForExistence(timeout: 5))
        app.buttons["core.crop.confirm"].tap()
        XCTAssertTrue(element("core.crop.comparison").waitForExistence(timeout: 5))
        app.buttons["core.crop.replaceFields"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
        reveal(name)
        XCTAssertEqual(name.value as? String, "示例用户")
    }

    func testCaptureCropSupportsCancelRetakeRotationAndSavedRestart() {
        openHomeAsGuest()
        app.buttons["core.tab.capture"].tap()
        app.buttons["core.capture.shutter"].tap()
        waitUntilEnabled(app.buttons["core.crop.rotate"])
        app.buttons["core.crop.cancel"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 5))
        app.buttons["core.capture.shutter"].tap()
        waitUntilEnabled(app.buttons["core.crop.retake"])
        app.buttons["core.crop.retake"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 5))
        app.buttons["core.capture.close"].tap()
        app.buttons["core.tab.cards"].tap()
        XCTAssertFalse(savedCardButton.exists)
        app.buttons["core.tab.capture"].tap()
        app.buttons["core.capture.shutter"].tap()
        waitUntilEnabled(app.buttons["core.crop.rotate"])
        app.buttons["core.crop.rotate"].tap()
        waitUntilEnabled(app.buttons["core.crop.reset"])
        app.buttons["core.crop.reset"].tap()
        attachCropScreenshot("R2-rotated-source")
        app.buttons["core.crop.previewButton"].tap()
        XCTAssertTrue(element("core.crop.confirm").waitForExistence(timeout: 5))
        app.buttons["core.crop.confirm"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = ["-UITesting", "-AppleInterfaceStyle", "Light"]
        app.launch()
        openHomeAsGuest()
        app.buttons["core.tab.cards"].tap()
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 5))
        savedCardButton.tap()
        app.buttons["core.detail.edit"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
        openCropFromReview()
        XCTAssertTrue(element("core.crop.corner.0").waitForExistence(timeout: 5))
        XCTAssertFalse(element("core.crop.legacyNotice").exists)
        app.buttons["core.crop.cancel"].tap()
    }

    func testDetailShowsImagesAndHandsWebsiteAndAddressToSystemApps() {
        openReviewForKnownGap()
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        let preview = app.buttons["core.detail.imagePreview"]
        XCTAssertTrue(preview.exists)
        attachCropScreenshot("R3-detail")
        preview.tap()
        XCTAssertTrue(element("screen.imageGallery").waitForExistence(timeout: 5))
        let image = app.images["core.image.content"]
        XCTAssertTrue(image.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["core.image.provenance"].label, "原始图片")
        app.buttons["core.image.zoomIn"].tap()
        waitForValue("200%", of: image)
        attachCropScreenshot("R3-original-zoomed")
        app.segmentedControls.buttons["处理图片"].tap()
        waitForValue("100%", of: image)
        XCTAssertEqual(app.staticTexts["core.image.provenance"].label, "处理图片")
        app.buttons["core.image.zoomIn"].tap()
        waitForValue("200%", of: image)
        app.buttons["core.image.reset"].tap()
        waitForValue("100%", of: image)
        app.buttons["core.image.zoomIn"].tap()
        waitForValue("200%", of: image)
        app.buttons["core.image.zoomOut"].tap()
        waitForValue("100%", of: image)
        attachCropScreenshot("R3-processed-image")
        app.buttons["core.image.close"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        let website = app.buttons["core.detail.website"]
        reveal(website)
        website.tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 10))
        app.activate()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 5))
        let address = app.buttons["core.detail.addressField"]
        reveal(address)
        address.tap()
        let maps = XCUIApplication(bundleIdentifier: "com.apple.Maps")
        XCTAssertTrue(maps.wait(for: .runningForeground, timeout: 10))
        app.activate()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 5))
        XCTAssertFalse(element("placeholder.sheet").exists)
    }

    func testDetailPhoneChoiceAndUnavailableActionsCanCopyAndEdit() {
        app.terminate()
        app.launchArguments.append("-UITestingContactActionsUnavailable")
        app.launch()
        openReviewForKnownGap()
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(element("screen.detail").waitForExistence(timeout: 3))
        app.buttons["core.detail.call"].tap()
        let office = app.buttons["座机：021-5555-0102"]
        XCTAssertTrue(office.waitForExistence(timeout: 3))
        office.tap()
        XCTAssertTrue(element("screen.contactActionFailure").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["core.contactAction.value"].label, "021-5555-0102")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "模拟器无法拨打电话")).firstMatch.exists)
        app.buttons["core.contactAction.copy"].tap()
        XCTAssertEqual(app.buttons["core.contactAction.copy"].label, "已复制")
        attachCropScreenshot("R3-phone-unavailable")
        app.buttons["core.contactAction.close"].tap()
        let email = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "core.detail.email.")).firstMatch
        reveal(email)
        email.tap()
        XCTAssertTrue(element("screen.contactActionFailure").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["core.contactAction.value"].label, "demo@example.com")
        app.buttons["core.contactAction.close"].tap()
        let website = app.buttons["core.detail.website"]
        reveal(website)
        website.tap()
        XCTAssertTrue(element("screen.contactActionFailure").waitForExistence(timeout: 5))
        app.buttons["core.contactAction.edit"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
    }

    func testMissingImagesStillAllowViewingAndEditingSavedFields() {
        openReviewForKnownGap()
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = ["-UITesting", "-UITestingRemoveSavedImages", "-AppleInterfaceStyle", "Light"]
        app.launch()
        openHomeAsGuest()
        app.buttons["core.tab.cards"].tap()
        XCTAssertTrue(savedCardButton.waitForExistence(timeout: 5))
        savedCardButton.tap()
        app.buttons["core.detail.imagePreview"].tap()
        XCTAssertTrue(element("core.image.unavailable").waitForExistence(timeout: 5))
        attachCropScreenshot("R3-missing-images")
        app.buttons["core.image.edit"].tap()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 5))
        XCTAssertTrue(element("core.review.imageUnavailable").exists)
        attachCropScreenshot("R3-edit-missing-image")
        let name = app.textFields["core.review.field.姓名"]
        reveal(name)
        name.tap()
        name.typeText(" 缺图仍可编辑")
        app.buttons["core.review.keyboardDone"].tap()
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.detail"].tap()
        XCTAssertTrue(app.staticTexts["示例用户 缺图仍可编辑"].waitForExistence(timeout: 5))
    }

    func testOfficeOnlyShortcutAndEmptyWebsiteAndAddress() {
        openReviewForKnownGap()
        for id in ["00000000-0000-0000-0000-000000000001", "00000000-0000-0000-0000-000000000003"] {
            let options = app.buttons["core.review.phone.options.\(id)"]
            reveal(options)
            options.tap()
            app.buttons["删除"].tap()
        }
        for field in ["网站", "工作地址"] {
            let row = app.textFields["core.review.field.\(field)"]
            reveal(row)
            app.buttons["清空\(field)"].tap()
        }
        app.buttons["core.review.save"].tap()
        XCTAssertTrue(element("screen.result").waitForExistence(timeout: 5))
        app.buttons["core.result.detail"].tap()
        app.buttons["core.detail.call"].tap()
        XCTAssertTrue(element("screen.contactActionFailure").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["core.contactAction.value"].label, "021-5555-0102")
        app.buttons["core.contactAction.close"].tap()
        XCTAssertFalse(app.buttons["core.detail.address"].isEnabled)
        let website = app.buttons["core.detail.website"]
        reveal(website)
        XCTAssertFalse(website.isEnabled)
        XCTAssertFalse(app.buttons["core.detail.addressField"].isEnabled)
    }

    private func waitForValue(_ value: String, of element: XCUIElement) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed)
    }

    private func openReviewForKnownGap() {
        openHomeAsGuest()
        app.buttons["core.tab.capture"].tap()
        XCTAssertTrue(element("screen.capture").waitForExistence(timeout: 3))
        captureFixtureAndConfirm()
        XCTAssertTrue(element("screen.review").waitForExistence(timeout: 3))
    }

    private func captureFixtureAndConfirm() {
        app.buttons["core.capture.shutter"].tap()
        XCTAssertTrue(element("screen.cropEditor").waitForExistence(timeout: 5))
        let whole = app.buttons["core.crop.keepWhole"]
        XCTAssertTrue(whole.waitForExistence(timeout: 5))
        waitUntilEnabled(whole)
        whole.tap()
        app.buttons["core.crop.previewButton"].tap()
        let confirm = app.buttons["core.crop.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
    }

    private func openCropFromReview() {
        let crop = app.buttons["core.review.perspectiveCorrection"]
        for _ in 0..<8 where !crop.isHittable { app.swipeDown() }
        crop.tap()
        XCTAssertTrue(element("screen.cropEditor").waitForExistence(timeout: 5))
        waitUntilEnabled(app.buttons["core.crop.previewButton"])
    }

    private func waitUntilEnabled(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 8))
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed)
    }

    private func attachCropScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openHomeAsGuest() {
        XCTAssertTrue(element("main.shell").waitForExistence(timeout: 5))
        XCTAssertFalse(element("screen.login").exists)
        app.buttons["core.tab.home"].tap()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 3))
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    private func reveal(_ element: XCUIElement, maximumSwipes: Int = 8) {
        for _ in 0..<maximumSwipes where !element.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(element.waitForExistence(timeout: 2))
    }

    private var savedCardButton: XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'core.cards.savedCard.'")
        ).firstMatch
    }

    private var groupedCardButton: XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'core.groupCards.card.'")
        ).firstMatch
    }
}
