import XCTest
import SwiftData
import UIKit
import Contacts
@testable import CamCardReplica

@MainActor
final class CamCardReplicaTests: XCTestCase {
    func testNavigationStartsAtLaunchWithCardsSelectedAndIdleCaptureFlow() {
        let navigation = AppNavigationModel()

        XCTAssertEqual(navigation.stage, .launch)
        XCTAssertEqual(navigation.selectedTab, .cards)
        XCTAssertTrue(navigation.path.isEmpty)
        XCTAssertEqual(navigation.captureState, .idle)
    }

    func testNavigationCanReturnToRootAndResetCapture() {
        let navigation = AppNavigationModel()
        navigation.push(.capture)
        navigation.captureState = .recognizing

        navigation.popToRoot()
        navigation.resetCapture()

        XCTAssertTrue(navigation.path.isEmpty)
        XCTAssertEqual(navigation.captureState, .idle)
    }

    func testFinishingLaunchEntersGuestCardsAndResetsTransientNavigation() {
        let navigation = AppNavigationModel()
        navigation.selectedTab = .profile
        navigation.push(.capture)
        navigation.captureState = .recognizing
        navigation.showPlaceholder(id: "test", title: "Test", source: "test")

        navigation.finishLaunch()

        XCTAssertEqual(navigation.stage, .main)
        XCTAssertEqual(navigation.selectedTab, .cards)
        XCTAssertTrue(navigation.path.isEmpty)
        XCTAssertEqual(navigation.captureState, .idle)
        XCTAssertNil(navigation.placeholderAction)
    }

    func testOptionalDemoLoginReturnsToOriginWithoutResettingOtherRoutes() {
        let navigation = AppNavigationModel(initialStage: .main)
        navigation.selectedTab = .profile
        navigation.push(.groupManagement)
        navigation.captureState = .reviewing
        navigation.openDemoLogin()
        navigation.openDemoLogin()
        XCTAssertEqual(navigation.path, [.groupManagement, .login])
        navigation.dismissDemoLogin()
        XCTAssertEqual(navigation.stage, .main)
        XCTAssertEqual(navigation.selectedTab, .profile)
        XCTAssertEqual(navigation.path, [.groupManagement])
        XCTAssertEqual(navigation.captureState, .reviewing)
    }

    func testLateLaunchCallbackCannotDismissAnOptionalLoginOrResetSelectedTab() {
        let navigation = AppNavigationModel()
        navigation.finishLaunch()
        navigation.selectedTab = .profile
        navigation.openDemoLogin()
        navigation.finishLaunch()
        XCTAssertEqual(navigation.path, [.login])
        XCTAssertEqual(navigation.selectedTab, .profile)
    }

    func testDismissLoginCannotPopAnUnrelatedCardDetail() {
        let navigation = AppNavigationModel(initialStage: .main)
        let id = UUID()
        navigation.push(.cardDetail(id))
        navigation.dismissDemoLogin()
        XCTAssertEqual(navigation.path, [.cardDetail(id)])
    }

    func testLoginCannotBecomeTheLaunchGateAndEveryColdSessionStartsAtCards() {
        let first = AppNavigationModel()
        first.openDemoLogin()
        XCTAssertTrue(first.path.isEmpty)
        first.finishLaunch()
        first.selectedTab = .home
        first.openDemoLogin()
        let relaunched = AppNavigationModel()
        relaunched.finishLaunch()
        XCTAssertEqual(relaunched.stage, .main)
        XCTAssertEqual(relaunched.selectedTab, .cards)
        XCTAssertTrue(relaunched.path.isEmpty)
    }

    func testPlaceholderActionHasStableIdentityAndSource() {
        let navigation = AppNavigationModel(initialStage: .main)

        navigation.showPlaceholder(
            id: "home.vip",
            title: "VIP 服务",
            source: "首页",
            symbol: "diamond.fill"
        )

        XCTAssertEqual(navigation.placeholderAction?.id, "home.vip")
        XCTAssertEqual(navigation.placeholderAction?.source, "首页")
        XCTAssertEqual(navigation.placeholderAction?.symbol, "diamond.fill")
    }

    func testSyntheticFixtureUsesReservedExampleDomain() {
        let fixture = FixtureCatalog.syntheticBusinessCard

        XCTAssertTrue(fixture.email.hasSuffix("@example.com"))
        XCTAssertEqual(fixture.assetName, "SyntheticBusinessCard")
        XCTAssertTrue(fixture.rawText.contains(fixture.company))
    }

    func testChineseCardParsingKeepsMissingWebsiteEmpty() {
        let draft = BusinessCardFieldParser.parse(
            """
            林晓
            星河科技有限公司
            产品经理
            手机：138 1234 5678
            邮箱：lin.xiao@example.com
            上海市浦东新区创新路 88 号
            """
        )

        XCTAssertEqual(draft.name, "林晓")
        XCTAssertEqual(draft.company, "星河科技有限公司")
        XCTAssertEqual(draft.jobTitle, "产品经理")
        XCTAssertEqual(draft.mobilePhone, "138 1234 5678")
        XCTAssertEqual(draft.email, "lin.xiao@example.com")
        XCTAssertEqual(draft.address, "上海市浦东新区创新路 88 号")
        XCTAssertTrue(draft.website.isEmpty)
    }

    func testEnglishCardParsingExtractsOnlyVisibleValues() {
        let draft = BusinessCardFieldParser.parse(
            """
            Avery Stone
            Product Designer
            Northwind Studio
            +1 415 555 0198
            avery@example.com
            https://www.example.com/avery
            88 Innovation Road, Seattle
            """
        )

        XCTAssertEqual(draft.name, "Avery Stone")
        XCTAssertEqual(draft.company, "Northwind Studio")
        XCTAssertEqual(draft.jobTitle, "Product Designer")
        XCTAssertEqual(draft.mobilePhone, "+1 415 555 0198")
        XCTAssertEqual(draft.email, "avery@example.com")
        XCTAssertEqual(draft.website, "https://www.example.com/avery")
        XCTAssertEqual(draft.address, "88 Innovation Road, Seattle")
    }

    func testMultiplePhoneTypesAreClassifiedWithoutLosingFax() {
        let draft = BusinessCardFieldParser.parse(
            """
            Jordan Lee
            Lee Consulting
            Managing Director
            Mobile: +1 415 555 0101
            Office: +1 415 555 0102
            Fax: +1 415 555 0103
            jordan@example.com
            """
        )

        XCTAssertEqual(draft.mobilePhone, "+1 415 555 0101")
        XCTAssertEqual(draft.officePhone, "+1 415 555 0102")
        XCTAssertEqual(draft.faxPhone, "+1 415 555 0103")
        XCTAssertTrue(BusinessCard(draft: draft).matches("0103"))
    }

    func testBilingualLabelsAreRemovedAndExpandedBusinessTermsAreClassified() {
        let draft = BusinessCardFieldParser.parse(
            """
            Mia Zhou 周米娅
            UX Designer 体验设计师
            Mosaic 示例研究所
            手机 / Mobile: +86 138 0000 0026
            座机 / Office: 021-5555-1026
            传真 / Fax: 021-5556-1026
            邮箱 / Email: user26@example.com
            网站 / Web: www.example.com/card-26
            地址 / Address: 示例市创新路 36 号
            """
        )

        XCTAssertEqual(draft.name, "Mia Zhou 周米娅")
        XCTAssertEqual(draft.company, "Mosaic 示例研究所")
        XCTAssertEqual(draft.jobTitle, "UX Designer 体验设计师")
        XCTAssertEqual(draft.mobilePhone, "+86 138 0000 0026")
        XCTAssertEqual(draft.officePhone, "021-5555-1026")
        XCTAssertEqual(draft.faxPhone, "021-5556-1026")
        XCTAssertEqual(draft.address, "示例市创新路 36 号")
    }

    func testCompanyRoomSuffixAndMobileRoleAreNotContactOrAddressLines() {
        let draft = BusinessCardFieldParser.parse(
            """
            Noah Xu
            徐诺
            Mobile Engineer
            Nimbus 测试工作室
            Mobile: +1 415 555 1027
            Address: 127 Example Avenue, Test City
            """
        )

        XCTAssertEqual(draft.name, "Noah Xu 徐诺")
        XCTAssertEqual(draft.company, "Nimbus 测试工作室")
        XCTAssertEqual(draft.jobTitle, "Mobile Engineer")
        XCTAssertEqual(draft.mobilePhone, "+1 415 555 1027")
        XCTAssertEqual(draft.address, "127 Example Avenue, Test City")
    }

    func testSingleLineBilingualNameRemainsAvailable() {
        let draft = BusinessCardFieldParser.parse(
            """
            陆川 LU CHUAN
            创意总监 Creative Director
            北岸 Example Design
            手机 / Mobile: +86 138 0000 0024
            地址 / Address: 示例市创新路 34 号
            """
        )

        XCTAssertEqual(draft.name, "陆川 LU CHUAN")
        XCTAssertEqual(draft.company, "北岸 Example Design")
    }

    func testRecognitionQualityPrefersCompleteContactText() {
        let partial = """
        Avery Stone
        Product Designer
        Northstar Example Labs
        """
        let complete = partial + """

        Mobile: +1 415 555 1011
        Email: user11@example.com
        Website: www.example.com/card-11
        Address: 111 Example Avenue, Test City
        """

        XCTAssertGreaterThan(
            BusinessCardRecognitionPipeline.recognitionQualityScore(complete),
            BusinessCardRecognitionPipeline.recognitionQualityScore(partial)
        )
    }

    func testRecognizedTextIsSortedByRowsThenColumns() {
        let lines = [
            RecognizedTextLine(text: "right", boundingBox: CGRect(x: 0.6, y: 0.8, width: 0.2, height: 0.1)),
            RecognizedTextLine(text: "bottom", boundingBox: CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.1)),
            RecognizedTextLine(text: "left", boundingBox: CGRect(x: 0.1, y: 0.81, width: 0.2, height: 0.1))
        ]

        XCTAssertEqual(RecognizedTextReadingOrder.sorted(lines).map(\.text), ["left", "right", "bottom"])
    }

    func testVisionRecognizesEnglishSyntheticCard() async throws {
        let imageData = makeTextImage(
            lines: ["AVERY STONE", "NORTHWIND STUDIO", "avery@example.com", "+1 415 555 0198"]
        )

        let rawText = try await VisionTextRecognizer.recognizeText(in: imageData)

        XCTAssertFalse(rawText.isEmpty)
        XCTAssertTrue(rawText.localizedCaseInsensitiveContains("AVERY"))
        XCTAssertTrue(rawText.localizedCaseInsensitiveContains("example.com"))
    }

    func testVisionRecognizesChineseSyntheticCard() async throws {
        let imageData = makeTextImage(
            lines: ["林晓", "星河科技有限公司", "产品经理", "138 1234 5678"],
            fontName: "PingFangSC-Semibold"
        )

        let rawText = try await VisionTextRecognizer.recognizeText(in: imageData)

        XCTAssertFalse(rawText.isEmpty)
        XCTAssertTrue(rawText.contains("138") || rawText.contains("林晓") || rawText.contains("星河"))
    }

    func testVisionReturnsEmptyTextForBlankImage() async throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 600))
        let data = renderer.pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1000, height: 600))
        }

        let rawText = try await VisionTextRecognizer.recognizeText(in: data)

        XCTAssertTrue(rawText.isEmpty)
    }

    func testManualEntryPreservesImageAndStartsWithEmptyDraft() {
        let imageData = Data([0x01, 0x02, 0x03])
        let session = CardImportSession(imageData: imageData)
        session.continueWithManualEntry()

        XCTAssertTrue(session.isManualEntry)
        XCTAssertEqual(session.state, .ready)
        XCTAssertEqual(session.draft, .empty)
        XCTAssertEqual(session.imageData, imageData)
    }

    func testStartingAndCancellingSelectionDoesNotDestroyExistingDraft() {
        let session = CardImportSession(draft: .fixture)

        session.beginNewImport()

        XCTAssertEqual(session.draft, .fixture)
        XCTAssertEqual(session.state, .idle)
    }

    func testImageStoreSavesLoadsAndDeletesOnlyRelativeCardPaths() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory)
        let imageData = makeTextImage(lines: ["IMAGE"])

        let relativePath = try store.save(imageData, for: UUID())

        XCTAssertTrue(relativePath.hasPrefix("CardImages/"))
        XCTAssertEqual(try store.load(relativePath: relativePath), imageData)
        XCTAssertThrowsError(try store.load(relativePath: "../outside.png"))

        try store.delete(relativePath: relativePath)
        XCTAssertNil(try store.load(relativePath: relativePath))
    }

    func testPerspectiveCorrectionProducesAReadableCroppedImage() throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 800))
        let sourceData = renderer.pngData { context in
            UIColor.darkGray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1200, height: 800))
            UIColor.white.setFill()
            context.cgContext.move(to: CGPoint(x: 150, y: 120))
            context.cgContext.addLine(to: CGPoint(x: 1080, y: 190))
            context.cgContext.addLine(to: CGPoint(x: 990, y: 690))
            context.cgContext.addLine(to: CGPoint(x: 210, y: 740))
            context.cgContext.closePath()
            context.cgContext.fillPath()
        }
        let quadrilateral = CardQuadrilateral(
            topLeft: CGPoint(x: 0.175, y: 0.85),
            topRight: CGPoint(x: 0.825, y: 0.7625),
            bottomRight: CGPoint(x: 0.9, y: 0.2375),
            bottomLeft: CGPoint(x: 0.125, y: 0.15)
        )

        let result = try CardPerspectiveCorrector.correctedImage(
            in: sourceData,
            quadrilateral: quadrilateral
        )
        let correctedImage = try XCTUnwrap(UIImage(data: result.imageData))

        XCTAssertTrue(result.didCorrectPerspective)
        XCTAssertEqual(result.quadrilateral, quadrilateral)
        XCTAssertGreaterThan(correctedImage.size.width, correctedImage.size.height)
        XCTAssertGreaterThan(result.imageData.count, 1_000)

        let automaticResult = try CardPerspectiveCorrector.correctSynchronously(sourceData)
        XCTAssertTrue(automaticResult.didCorrectPerspective)
        XCTAssertNotNil(automaticResult.quadrilateral)
        XCTAssertNotNil(UIImage(data: automaticResult.imageData))
    }

    func testPersistenceCreatesUpdatesSearchesAndDeletesCardWithImage() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let imageStore = CardImageStore(baseDirectory: directory)
        let container = try ModelContainer(
            for: BusinessCard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let imageData = makeTextImage(lines: ["PERSISTED CARD"])
        let created = try BusinessCardPersistence.save(
            draft: .fixture,
            imageData: imageData,
            editingCardID: nil,
            in: context,
            imageStore: imageStore,
            now: Date(timeIntervalSince1970: 100)
        )

        XCTAssertEqual(try context.fetch(FetchDescriptor<BusinessCard>()).count, 1)
        XCTAssertEqual(try imageStore.load(relativePath: created.originalImagePath), imageData)
        XCTAssertTrue(created.matches("远山"))
        XCTAssertTrue(created.matches("demo@example"))
        XCTAssertFalse(created.matches("不存在的字段"))

        var editedDraft = created.draft
        editedDraft.name = "已编辑姓名"
        editedDraft.notes = "课程作业备注"
        let updated = try BusinessCardPersistence.save(
            draft: editedDraft,
            imageData: imageData,
            editingCardID: created.id,
            in: context,
            imageStore: imageStore,
            now: Date(timeIntervalSince1970: 200)
        )

        XCTAssertEqual(try context.fetch(FetchDescriptor<BusinessCard>()).count, 1)
        XCTAssertEqual(updated.name, "已编辑姓名")
        XCTAssertEqual(updated.notes, "课程作业备注")
        XCTAssertEqual(updated.updatedAt, Date(timeIntervalSince1970: 200))

        let savedPath = updated.originalImagePath
        try BusinessCardPersistence.delete(updated, in: context, imageStore: imageStore)

        XCTAssertTrue(try context.fetch(FetchDescriptor<BusinessCard>()).isEmpty)
        XCTAssertNil(try imageStore.load(relativePath: savedPath))
    }

    func testSwiftDataRecordSurvivesContainerRecreation() throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let databaseURL = directory.appendingPathComponent("restart.store")
        let schema = Schema([BusinessCard.self])
        let configuration = ModelConfiguration(
            "RestartTest",
            schema: schema,
            url: databaseURL,
            cloudKitDatabase: .none
        )
        let expectedID: UUID

        do {
            let firstContainer = try ModelContainer(for: schema, configurations: configuration)
            let firstContext = ModelContext(firstContainer)
            let card = BusinessCard(draft: .fixture)
            expectedID = card.id
            firstContext.insert(card)
            try firstContext.save()
        }

        do {
            let secondConfiguration = ModelConfiguration(
                "RestartTest",
                schema: schema,
                url: databaseURL,
                cloudKitDatabase: .none
            )
            let secondContainer = try ModelContainer(for: schema, configurations: secondConfiguration)
            let secondContext = ModelContext(secondContainer)
            let restoredCards = try secondContext.fetch(FetchDescriptor<BusinessCard>())

            XCTAssertEqual(restoredCards.count, 1)
            XCTAssertEqual(restoredCards.first?.id, expectedID)
            XCTAssertEqual(restoredCards.first?.email, FixtureCatalog.syntheticBusinessCard.email)
        }
    }

    func testCardGroupsCreateRenameAssignAndDeleteWithoutDeletingCard() throws {
        let container = try ModelContainer(
            for: BusinessCard.self,
            CardGroup.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let card = BusinessCard(draft: .fixture)
        context.insert(card)

        let group = try CardGroupStore.create(
            name: "  课程同学  ",
            groups: [],
            in: context,
            now: Date(timeIntervalSince1970: 100)
        )
        XCTAssertEqual(group.name, "课程同学")
        XCTAssertEqual(group.sortOrder, 0)

        try CardGroupStore.setGroups(
            [group.id],
            for: card,
            availableGroups: [group],
            in: context,
            now: Date(timeIntervalSince1970: 200)
        )
        XCTAssertEqual(card.groupIDs, [group.id])
        XCTAssertEqual(CardGroupStore.groupNames(for: card, groups: [group]), ["课程同学"])

        try CardGroupStore.rename(group, to: "移动开发", groups: [group], in: context)
        XCTAssertEqual(group.name, "移动开发")

        XCTAssertThrowsError(
            try CardGroupStore.create(name: "移动开发", groups: [group], in: context)
        ) { error in
            XCTAssertEqual(error as? CardGroupStoreError, .duplicateName)
        }

        try CardGroupStore.delete(group, cards: [card], in: context)
        XCTAssertTrue(card.groupIDs.isEmpty)
        XCTAssertEqual(try context.fetch(FetchDescriptor<BusinessCard>()).count, 1)
        XCTAssertTrue(try context.fetch(FetchDescriptor<CardGroup>()).isEmpty)
    }

    func testSmartGroupFiltersUsePersistedFields() {
        let now = Date(timeIntervalSince1970: 10_000_000)
        let groupID = UUID()
        let grouped = BusinessCard(
            draft: .fixture,
            groupIDs: [groupID],
            createdAt: now,
            updatedAt: now
        )
        var minimalDraft = BusinessCardDraft.empty
        minimalDraft.name = "旧名片"
        let oldUngrouped = BusinessCard(
            draft: minimalDraft,
            createdAt: now.addingTimeInterval(-40 * 86_400),
            updatedAt: now.addingTimeInterval(-40 * 86_400)
        )

        XCTAssertEqual(GroupCardFilter.cards([grouped, oldUngrouped], matching: .custom(groupID), now: now).map(\.id), [grouped.id])
        XCTAssertEqual(GroupCardFilter.cards([grouped, oldUngrouped], matching: .recentlyAdded, now: now).map(\.id), [grouped.id])
        XCTAssertEqual(GroupCardFilter.cards([grouped, oldUngrouped], matching: .ungrouped, now: now).map(\.id), [oldUngrouped.id])
        XCTAssertEqual(GroupCardFilter.cards([grouped, oldUngrouped], matching: .byJob, now: now).map(\.id), [grouped.id])
        XCTAssertEqual(GroupCardFilter.cards([grouped, oldUngrouped], matching: .byCity, now: now).map(\.id), [grouped.id])
    }

    func testSystemContactMappingUsesOnlyConfirmedCardFields() throws {
        var draft = BusinessCardDraft.fixture
        draft.officePhone = "021-5555-0198"
        draft.faxPhone = "021-5555-0199"
        draft.notes = "不应写入需要额外 entitlement 的联系人备注"

        let contact = try SystemContactExporter.makeContact(from: draft)

        XCTAssertEqual(contact.contactType, .person)
        XCTAssertEqual(contact.givenName, draft.name)
        XCTAssertEqual(contact.organizationName, draft.company)
        XCTAssertEqual(contact.jobTitle, draft.jobTitle)
        XCTAssertEqual(
            contact.phoneNumbers.map(\.value.stringValue),
            [draft.mobilePhone, draft.officePhone, draft.faxPhone]
        )
        XCTAssertEqual(contact.phoneNumbers.last?.label, CNLabelPhoneNumberWorkFax)
        XCTAssertEqual(contact.emailAddresses.map { $0.value as String }, [draft.email])
        XCTAssertEqual(contact.urlAddresses.map { $0.value as String }, [draft.website])
        XCTAssertEqual(contact.postalAddresses.first?.value.street, draft.address)
    }

    func testSystemContactMappingRequiresANameOrCompany() {
        XCTAssertThrowsError(try SystemContactExporter.makeContact(from: .empty)) { error in
            guard case ContactExportError.missingIdentity = error else {
                return XCTFail("Expected missingIdentity, got \(error)")
            }
        }
    }

    private func makeTextImage(lines: [String], fontName: String = "HelveticaNeue-Bold") -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1400, height: 800))
        return renderer.pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1400, height: 800))

            let font = UIFont(name: fontName, size: 64) ?? UIFont.systemFont(ofSize: 64, weight: .bold)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.black
            ]
            for (index, line) in lines.enumerated() {
                NSString(string: line).draw(
                    at: CGPoint(x: 90, y: 80 + CGFloat(index) * 145),
                    withAttributes: attributes
                )
            }
        }
    }

    private func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CamCardReplicaTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
