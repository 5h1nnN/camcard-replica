import XCTest
import Contacts
import SwiftData
import ImageIO
import CryptoKit
@testable import CamCardReplica

/// Explicit opt-in tests against an isolated simulator's real Contacts database.
/// Run each permission case separately; exclude this class from the normal suite.
@MainActor
final class SystemContactsIntegrationTests: XCTestCase {
    override func setUpWithError() throws {
        guard ProcessInfo.processInfo.environment["R5_ENABLE_SYSTEM_INTEGRATION"] == "1" else {
            throw XCTSkip("Opt in with Tools/prepare_r5_system_tests.py on the dedicated simulator")
        }
    }

    private let store = CNContactStore()
    private var keys: [CNKeyDescriptor] {
        [CNContactIdentifierKey, CNContactTypeKey, CNContactGivenNameKey, CNContactOrganizationNameKey,
         CNContactJobTitleKey, CNContactPhoneNumbersKey, CNContactEmailAddressesKey,
         CNContactUrlAddressesKey, CNContactPostalAddressesKey].map { $0 as CNKeyDescriptor }
    }

    func testAuthorizedCreateUpdateAndReadBackEveryValue() async throws {
        XCTAssertEqual(CNContactStore.authorizationStatus(for: .contacts), .authorized)
        try await exerciseWrite(expectedPermission: .authorized)
    }

    func testLimitedCreateUpdateAndReadBackOwnContact() async throws {
        XCTAssertEqual(CNContactStore.authorizationStatus(for: .contacts), .limited)
        try await exerciseWrite(expectedPermission: .limited)
    }

    func testDeniedPermissionReturnsActionableError() async throws {
        XCTAssertFalse(ProcessInfo.processInfo.arguments.contains("-UITesting"))
        XCTAssertEqual(CNContactStore.authorizationStatus(for: .contacts), .denied)
        var draft = BusinessCardDraft.empty
        draft.name = "Cardly R5 Denied Probe"
        do {
            _ = try await SystemContactExporter.export(draft: draft)
            XCTFail("Denied permission must not report a saved contact")
        } catch ContactExportError.permissionDenied {
            try attach("real-contacts-denied", ["authorizationRawValue": CNContactStore.authorizationStatus(for: .contacts).rawValue,
                                               "result": "permissionDenied", "usedUITestingSubstitute": false,
                                               "readBackWhileDenied": "notAllowed; audit after restoring authorization"])
        }
    }

    func testAfterAuthorizationRestoredDeniedProbeDoesNotExist() throws {
        XCTAssertEqual(CNContactStore.authorizationStatus(for: .contacts), .authorized)
        let contacts = try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: "Cardly R5 Denied Probe"), keysToFetch: keys)
        XCTAssertTrue(contacts.isEmpty)
        try attach("real-contacts-denial-audit", ["matchingDeniedProbeCount": contacts.count, "authorizationRawValue": CNContactStore.authorizationStatus(for: .contacts).rawValue])
    }

    func testReadBackRealUIExportAndItsAutomaticFinalFieldChain() throws {
        XCTAssertEqual(CNContactStore.authorizationStatus(for: .contacts), .authorized)
        let contacts = try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingEmailAddress: "morgan.reed@example.com"), keysToFetch: keys)
        XCTAssertEqual(contacts.count, 1, "UI create then update must retain one actual system contact")
        let contact = try XCTUnwrap(contacts.first)
        XCTAssertEqual(contact.givenName, "Morgan Reed R5 Verified")
        XCTAssertEqual(contact.phoneNumbers.count, 4)
        XCTAssertEqual(contact.emailAddresses.count, 2)
        let container = try ModelContainer(for: BusinessCard.self, CardGroup.self)
        let card = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<BusinessCard>()).first { $0.name == "Morgan Reed R5 Verified" })
        XCTAssertEqual(card.systemContactIdentifier, contact.identifier)
        XCTAssertFalse(contact.identifier.hasPrefix("UITestContact-"))
        XCTAssertEqual(card.initialRecognition?.fields.name, "Morgan Reed")
        XCTAssertFalse(card.ocrRawText.isEmpty)
        XCTAssertTrue(card.hasVerifiedOriginal)
        XCTAssertNotNil(try CardImageStore.live.load(relativePath: card.originalImagePath))
        XCTAssertNotNil(try CardImageStore.live.load(relativePath: card.processedImagePath))
        let encoder = JSONEncoder()
        try attach("real-ui-contacts-readback", ["contact": Self.json(contact), "identifierMatchesSavedCard": true,
                 "initialAutomaticSnapshot": try JSONSerialization.jsonObject(with: encoder.encode(try XCTUnwrap(card.initialRecognition))),
                 "finalConfirmedFields": try JSONSerialization.jsonObject(with: encoder.encode(card.draft)),
                 "reviewAction": "UI appended R5 Verified to the automatically recognized name",
                 "usedUITestingSubstitute": false])
        // Leave this synthetic UI contact available for the limited-access UI
        // selection. The dedicated simulator and explicit cleanup bound its scope.
    }

    func testCleanUpOnlyTheRealUIFixture() throws {
        XCTAssertEqual(CNContactStore.authorizationStatus(for: .contacts), .authorized)
        let contacts = try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingEmailAddress: "morgan.reed@example.com"), keysToFetch: keys)
        for contact in contacts where contact.givenName == "Morgan Reed R5 Verified" {
            try delete(contact.identifier)
        }
        let remaining = try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingEmailAddress: "morgan.reed@example.com"), keysToFetch: keys)
        XCTAssertTrue(remaining.isEmpty)
        try attach("real-contacts-cleanup", ["remainingFixtureContacts": remaining.count, "scope": "Only the R5 UI fixture; never delete the address book"])
    }

    func testReadBackRealImportedImageFormat() throws {
        try readImportedImageFormat()
    }

    func testReadBackRealImportedHEIC() throws {
        try readImportedImageFormat(expectedTypes: ["public.heic", "public.heif"])
    }

    func testReadBackRealImportedJPEG() throws {
        try readImportedImageFormat(expectedTypes: ["public.jpeg"])
    }

    private func readImportedImageFormat(expectedTypes: Set<String>? = nil) throws {
        XCTAssertFalse(ProcessInfo.processInfo.arguments.contains("-UITesting"))
        let container = try ModelContainer(for: BusinessCard.self, CardGroup.self)
        let card = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<BusinessCard>()).first)
        let original = try XCTUnwrap(CardImageStore.live.load(relativePath: card.originalImagePath))
        let processed = try XCTUnwrap(CardImageStore.live.load(relativePath: card.processedImagePath))
        let source = try XCTUnwrap(CGImageSourceCreateWithData(original as CFData, nil))
        let type = try XCTUnwrap(CGImageSourceGetType(source)) as String
        if let expectedTypes { XCTAssertTrue(expectedTypes.contains(type), "Unexpected original format: \(type)") }
        XCTAssertEqual(card.initialRecognition?.fields.name, "Morgan Reed")
        XCTAssertTrue(card.hasVerifiedOriginal)
        XCTAssertEqual(card.draft.phones.filter { !$0.value.isEmpty }.count, 4)
        XCTAssertEqual(card.draft.emails.filter { !$0.value.isEmpty }.count, 2)
        try attach("real-import-format", ["originalUTI": type, "originalPath": card.originalImagePath ?? "",
                   "processedPath": card.processedImagePath ?? "", "originalBytes": original.count, "processedBytes": processed.count,
                   "originalSHA256": SHA256.hash(data: original).map { String(format: "%02x", $0) }.joined(),
                   "rawOCR": card.ocrRawText, "automaticName": card.initialRecognition?.fields.name ?? "", "finalName": card.name,
                   "usedUITestingSubstitute": false])
    }

    private func exerciseWrite(expectedPermission: CNAuthorizationStatus) async throws {
        XCTAssertFalse(ProcessInfo.processInfo.arguments.contains("-UITesting"))
        let marker = "Cardly R5 " + UUID().uuidString
        var draft = BusinessCardDraft.empty
        draft.name = marker
        draft.company = "R5 Synthetic Validation Lab"
        draft.jobTitle = "Test Engineer"
        draft.phones = [.init(kind: .mobile, value: "13900009001"), .init(kind: .mobile, value: "13900009002"),
                        .init(kind: .office, value: "010-5555-9001"), .init(kind: .fax, value: "010-5556-9001")]
        draft.emails = [.init(kind: .work, value: "r5.work@example.com"), .init(kind: .personal, value: "r5.home@example.com")]
        draft.website = "https://example.com/r5"
        draft.address = "Synthetic City, Test Road 9001"
        let first = try await SystemContactExporter.export(draft: draft)
        defer { try? delete(first.identifier) }
        XCTAssertTrue(first.createdNewContact)
        XCTAssertFalse(first.identifier.hasPrefix("UITestContact-"))
        let saved = try store.unifiedContact(withIdentifier: first.identifier, keysToFetch: keys)
        XCTAssertEqual(saved.givenName, marker)
        XCTAssertEqual(saved.organizationName, draft.company)
        XCTAssertEqual(saved.jobTitle, draft.jobTitle)
        XCTAssertEqual(saved.phoneNumbers.map(\.value.stringValue), draft.phones.map(\.value))
        XCTAssertEqual(saved.phoneNumbers.map(\.label), [CNLabelPhoneNumberMobile, CNLabelPhoneNumberMobile, CNLabelWork, CNLabelPhoneNumberWorkFax])
        XCTAssertEqual(saved.emailAddresses.map { $0.value as String }, draft.emails.map(\.value))
        XCTAssertEqual(saved.emailAddresses.map(\.label), [CNLabelWork, CNLabelHome])
        XCTAssertEqual(saved.urlAddresses.first?.value as String?, draft.website)
        XCTAssertEqual(saved.postalAddresses.first?.value.street, draft.address)
        let createdJSON = Self.json(saved)
        draft.name += " Updated"
        draft.phones = [.init(kind: .office, value: "010-5555-9002")]
        draft.emails = [.init(kind: .other, value: "r5.updated@example.com")]
        draft.website = ""
        draft.address = ""
        let second = try await SystemContactExporter.export(draft: draft, existingIdentifier: first.identifier)
        XCTAssertFalse(second.createdNewContact)
        XCTAssertEqual(second.identifier, first.identifier)
        let updated = try store.unifiedContact(withIdentifier: first.identifier, keysToFetch: keys)
        XCTAssertEqual(updated.givenName, draft.name)
        XCTAssertEqual(updated.phoneNumbers.map(\.value.stringValue), draft.phones.map(\.value))
        XCTAssertEqual(updated.phoneNumbers.map(\.label), [CNLabelWork])
        XCTAssertEqual(updated.emailAddresses.map { $0.value as String }, draft.emails.map(\.value))
        XCTAssertEqual(updated.emailAddresses.map(\.label), [CNLabelOther])
        XCTAssertTrue(updated.urlAddresses.isEmpty)
        XCTAssertTrue(updated.postalAddresses.isEmpty)
        try delete(first.identifier)
        let remaining = try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: marker), keysToFetch: keys)
        XCTAssertTrue(remaining.isEmpty)
        try attach("real-contacts-\(expectedPermission.rawValue)", ["authorizationRawValue": expectedPermission.rawValue,
                   "created": createdJSON, "updated": Self.json(updated), "sameIdentifier": first.identifier == second.identifier,
                   "remainingAfterCleanup": remaining.count, "usedUITestingSubstitute": false])
    }

    private func delete(_ id: String) throws {
        guard let contact = try? store.unifiedContact(withIdentifier: id, keysToFetch: keys),
              let mutable = contact.mutableCopy() as? CNMutableContact else { return }
        let request = CNSaveRequest(); request.delete(mutable); try store.execute(request)
    }
    private static func json(_ contact: CNContact) -> [String: Any] {
        ["identifier": contact.identifier, "name": contact.givenName, "company": contact.organizationName, "jobTitle": contact.jobTitle,
         "phones": contact.phoneNumbers.map { ["value": $0.value.stringValue, "label": $0.label ?? ""] },
         "emails": contact.emailAddresses.map { ["value": $0.value as String, "label": $0.label ?? ""] },
         "websites": contact.urlAddresses.map { $0.value as String }, "addresses": contact.postalAddresses.map { $0.value.street }]
    }
    private func attach(_ name: String, _ json: [String: Any]) throws {
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name + ".json"; attachment.lifetime = .keepAlways; add(attachment)
    }
}
