import XCTest
import Contacts
import SwiftData
import UIKit
@testable import CamCardReplica

@MainActor
final class MultiContactTests: XCTestCase {
    func testMixedInlineLabelsAndDuplicateValuesKeepCorrectTypes() {
        let draft = BusinessCardFieldParser.parse("""
        Morgan Reed
        Example Systems Ltd
        Product Manager
        Mobile: 13800004401 / 13800004402; Office: 021-5555-4400; Fax: 021-5556-4400
        Mobile: 138 0000 4401
        morgan@example.com; mr.work@example.com; MORGAN@example.com
        """)
        XCTAssertEqual(draft.phones.map(\.kind), [.mobile, .mobile, .office, .fax])
        XCTAssertEqual(draft.phones.map(\.value), ["13800004401", "13800004402", "021-5555-4400", "021-5556-4400"])
        XCTAssertEqual(draft.emails.map(\.value), ["morgan@example.com", "mr.work@example.com"])
        XCTAssertTrue(draft.website.isEmpty)
    }

    func testEmailLabelsPreserveSameValueWithDifferentTypes() {
        let draft = BusinessCardFieldParser.parse("Work: shared@example.com / Personal: shared@example.com\nWork: SHARED@example.com")
        XCTAssertEqual(draft.emails.map(\.value), ["shared@example.com", "shared@example.com"])
        XCTAssertEqual(draft.emails.map(\.kind), [.work, .personal])
    }

    func testExtraMobileIsNeverReclassifiedAsOfficeToFillSlot() {
        let draft = BusinessCardFieldParser.parse("Mobile: 13800004401\nMobile: 13800004402")
        XCTAssertEqual(draft.phones.map(\.kind), [.mobile, .mobile])
        XCTAssertTrue(draft.officePhone.isEmpty)
    }

    func testOCRLabelVariantsAndShortLabelsRemainTyped() {
        let draft = BusinessCardFieldParser.parse("M: 13800004401\nOffce: 021-5555-4400\nT: 021-5555-4401\nF: 021-5556-4400")
        XCTAssertEqual(draft.phones.map(\.kind), [.mobile, .office, .office, .fax])
        XCTAssertEqual(draft.phones.count, 4)
    }

    func testDiscardedDraftDoesNotMutateSavedCard() {
        let card = BusinessCard(draft: .fixture)
        let saved = card.draft
        var discarded = card.draft
        discarded.phones[0].value = "13800004402"
        discarded.phones.removeLast()
        discarded.emails.append(CardEmail(value: "discarded@example.com"))
        XCTAssertEqual(card.draft, saved)
        XCTAssertFalse(card.matches("discarded@example.com"))
    }

    func testDraftAndModelPreserveIDsOrderingAndAllTypes() throws {
        var draft = BusinessCardDraft.fixture
        draft.phones.append(CardPhone(kind: .mobile, value: "13800004402"))
        draft.emails.append(CardEmail(kind: .personal, value: "second@example.com"))
        let container = try ModelContainer(for: BusinessCard.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let card = BusinessCard(draft: draft, systemContactIdentifier: "existing-binding")
        context.insert(card)
        try context.save()
        XCTAssertEqual(card.draft, draft)
        draft.phones.swapAt(0, 3)
        draft.phones[0].kind = .other
        draft.emails[1].kind = .other
        card.apply(draft)
        try context.save()
        XCTAssertEqual(card.draft.phones, draft.phones)
        XCTAssertEqual(card.draft.emails, draft.emails)
        XCTAssertEqual(card.systemContactIdentifier, "existing-binding")
        XCTAssertTrue(card.matches("13800004402"))
        XCTAssertTrue(card.matches("SECOND@EXAMPLE"))
    }

    func testRemovingAllValuesDoesNotResurrectLegacyScalars() throws {
        let card = BusinessCard(draft: .fixture)
        var draft = card.draft
        draft.phones.removeAll()
        draft.emails.removeAll()
        card.apply(draft)
        XCTAssertTrue(card.draft.phones.isEmpty)
        XCTAssertTrue(card.draft.emails.isEmpty)
        XCTAssertTrue(card.mobilePhone.isEmpty)
        XCTAssertTrue(card.email.isEmpty)
        let contact = try SystemContactExporter.makeContact(from: card.draft)
        XCTAssertTrue(contact.phoneNumbers.isEmpty)
        XCTAssertTrue(contact.emailAddresses.isEmpty)
    }

    func testUpdatingSameContactKeepsIdentifierAndMapsEveryValueAndLabel() throws {
        var draft = BusinessCardDraft.fixture
        let contact = try SystemContactExporter.makeContact(from: draft)
        let identifier = contact.identifier
        draft.phones.append(CardPhone(kind: .mobile, value: "13800004402"))
        draft.phones.append(CardPhone(kind: .other, value: "010-5555-4403"))
        draft.emails.append(CardEmail(kind: .personal, value: "second@example.com"))
        draft.emails.append(CardEmail(kind: .other, value: "third@example.com"))
        try SystemContactExporter.populate(contact, from: draft)
        XCTAssertEqual(contact.identifier, identifier)
        XCTAssertEqual(contact.phoneNumbers.map(\.value.stringValue), draft.phones.map(\.value))
        XCTAssertEqual(contact.phoneNumbers.map(\.label), [CNLabelPhoneNumberMobile, CNLabelWork, CNLabelPhoneNumberWorkFax, CNLabelPhoneNumberMobile, CNLabelOther])
        XCTAssertEqual(contact.emailAddresses.map { $0.value as String }, draft.emails.map(\.value))
        XCTAssertEqual(contact.emailAddresses.map(\.label), [CNLabelWork, CNLabelHome, CNLabelOther])
        draft.phones.removeLast()
        draft.emails.removeLast()
        try SystemContactExporter.populate(contact, from: draft)
        XCTAssertEqual(contact.identifier, identifier)
        XCTAssertEqual(contact.phoneNumbers.count, draft.phones.count)
        XCTAssertEqual(contact.emailAddresses.count, draft.emails.count)
    }

    func testPhoneSearchAndEmptyQueriesDoNotMisMatchText() {
        var draft = BusinessCardDraft.fixture
        draft.mobilePhone = "138 0000 0030"
        let card = BusinessCard(draft: draft)
        for query in ["13800000030", "138-0000-0030", "+86 13800000030", "(138) 0000-0030"] {
            XCTAssertTrue(card.matches(query), query)
        }
        XCTAssertTrue(card.matches("  "))
        XCTAssertFalse(card.matches("不存在的公司"))
        XCTAssertFalse(card.matches("abc13800000030"))
        XCTAssertFalse(card.matches("13900000030"))
    }

    func testRealLegacyFileStoreUpgradesAndMigrationIsIdempotent() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("legacy.store")
        let cardID = UUID(), groupID = UUID()
        var expectedPhoneIDs: [UUID] = []
        var expectedEmailIDs: [UUID] = []
        let store = CardImageStore(baseDirectory: directory)
        let imageBytes = UIGraphicsImageRenderer(size: CGSize(width: 80, height: 40)).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 80, height: 40))
        }
        let imagePath = try store.save(imageBytes, for: cardID)
        try autoreleasepool {
            let schema = Schema([LegacyContactSchema.BusinessCard.self, LegacyContactSchema.CardGroup.self])
            let configuration = ModelConfiguration("Upgrade", schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: configuration)
            let card = LegacyContactSchema.BusinessCard(id: cardID, groupID: groupID)
            card.originalImagePath = imagePath
            container.mainContext.insert(card)
            container.mainContext.insert(LegacyContactSchema.CardGroup(id: groupID))
            try container.mainContext.save()
        }
        try autoreleasepool {
            let schema = Schema([BusinessCard.self, CardGroup.self])
            let configuration = ModelConfiguration("Upgrade", schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: configuration)
            let context = container.mainContext
            let card = try XCTUnwrap(context.fetch(FetchDescriptor<BusinessCard>()).first)
            XCTAssertNil(card.phoneItems)
            XCTAssertNil(card.emailItems)
            XCTAssertFalse(card.hasVerifiedOriginal)
            XCTAssertNil(card.processedImagePath)
            XCTAssertNil(card.initialRecognitionData)
            XCTAssertNil(card.latestRecognitionData)
            XCTAssertEqual(try CardContactMigration.materializeLegacyContacts(in: context), 1)
            XCTAssertEqual(try CardContactMigration.materializeLegacyContacts(in: context), 0)
            XCTAssertEqual(card.id, cardID)
            XCTAssertEqual(card.groupIDs, [groupID])
            XCTAssertEqual(card.name, "Legacy Example")
            XCTAssertEqual(card.company, "Example Systems")
            XCTAssertEqual(card.jobTitle, "Engineer")
            XCTAssertEqual(card.ocrRawText, "LEGACY RAW TEXT")
            XCTAssertEqual(card.notes, "Keep this note")
            XCTAssertEqual(card.website, "https://example.com")
            XCTAssertEqual(card.address, "88 Example Road")
            XCTAssertTrue(card.isFavorite)
            XCTAssertEqual(card.createdAt, Date(timeIntervalSince1970: 1_700_000_000))
            XCTAssertEqual(card.updatedAt, Date(timeIntervalSince1970: 1_700_001_234))
            XCTAssertEqual(card.systemContactIdentifier, "legacy-contact-binding")
            XCTAssertEqual(card.draft.phones.map(\.value), ["+86 138 0000 0030", "021-5555-4400", "021-5556-4400"])
            XCTAssertEqual(card.draft.emails.map(\.value), ["legacy@example.com"])
            XCTAssertEqual(try store.load(relativePath: card.originalImagePath), imageBytes)
            let group = try XCTUnwrap(context.fetch(FetchDescriptor<CardGroup>()).first)
            XCTAssertEqual(group.id, groupID)
            XCTAssertEqual(group.name, "Legacy Group")
            XCTAssertEqual(group.sortOrder, 3)
            var draft = card.draft
            draft.phones.append(CardPhone(kind: .mobile, value: "13800004402"))
            draft.emails.append(CardEmail(value: "new@example.com"))
            expectedPhoneIDs = draft.phones.map(\.id)
            expectedEmailIDs = draft.emails.map(\.id)
            card.apply(draft)
            try context.save()
        }
        try autoreleasepool {
            let schema = Schema([BusinessCard.self, CardGroup.self])
            let configuration = ModelConfiguration("Upgrade", schema: schema, url: url, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: configuration)
            XCTAssertEqual(try CardContactMigration.materializeLegacyContacts(in: container.mainContext), 0)
            let card = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<BusinessCard>()).first)
            XCTAssertEqual(card.draft.phones.count, 4)
            XCTAssertEqual(card.draft.emails.count, 2)
            XCTAssertEqual(card.draft.phones.map(\.id), expectedPhoneIDs)
            XCTAssertEqual(card.draft.emails.map(\.id), expectedEmailIDs)
            let restoredImage = try XCTUnwrap(store.load(relativePath: card.originalImagePath))
            XCTAssertNotNil(UIImage(data: restoredImage))
            XCTAssertTrue(card.matches("13800004402"))
            XCTAssertTrue(card.matches("new@example.com"))
            XCTAssertEqual(card.systemContactIdentifier, "legacy-contact-binding")
        }
    }
}
