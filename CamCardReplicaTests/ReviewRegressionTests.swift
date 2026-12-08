import XCTest
import CryptoKit
import Contacts
import SwiftData
import UIKit
@testable import CamCardReplica

@MainActor
final class ReviewRegressionTests: XCTestCase {
    func testReviewDatasetCharacterization() async throws {
        var reports: [[String: Any]] = []
        for fixture in try fixtures() {
            let data = try Data(contentsOf: fixtureRoot().appendingPathComponent(fixture.image))
            let result = await BusinessCardRecognitionPipeline.process(data)
            XCTAssertFalse(result.didFailRecognition, fixture.id)
            XCTAssertTrue(result.issues.isEmpty, fixture.id)
            XCTAssertEqual(!result.rawText.isEmpty, fixture.expectsText, fixture.id)
            reports.append([
                "id": fixture.id, "inputSHA256": fixture.sha256, "automaticRawText": result.rawText,
                "selectedSource": result.selectedSource.rawValue,
                "expected": ["mobile": fixture.contacts.mobile, "office": fixture.contacts.office,
                             "fax": fixture.contacts.fax, "emails": fixture.contacts.emails],
                "actual": ["mobile": result.draft.phones.filter { $0.kind == .mobile }.map(\.value),
                           "office": result.draft.phones.filter { $0.kind == .office }.map(\.value),
                           "fax": result.draft.phones.filter { $0.kind == .fax }.map(\.value),
                           "emails": result.draft.emails.map(\.value)],
                "valueMetrics": contactMetrics(expected: fixture.contacts, actual: result.draft),
                "issues": result.issues.map { ["stage": $0.stage.rawValue, "domain": $0.domain, "code": $0.code] as [String: Any] }
            ])
        }
        let report = try JSONSerialization.data(withJSONObject: ["diagnosticOnly": true, "cases": reports], options: [.prettyPrinted, .sortedKeys])
        let attachment = XCTAttachment(data: report, uniformTypeIdentifier: "public.json")
        attachment.name = "review-regression-characterization.json"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testMultiValueMetricsPenalizeMissingExtraAndWrongTypeValues() {
        let expected = ReviewFixture.Contacts(mobile: ["13800004401", "13800004402"], office: [], fax: [], emails: [])
        var draft = BusinessCardDraft.empty
        draft.mobilePhone = "138 0000 4401"
        draft.officePhone = "13800004402"
        let metrics = contactMetrics(expected: expected, actual: draft)
        XCTAssertEqual(metrics["mobile"]?["recall"], 0.5)
        XCTAssertEqual(metrics["mobile"]?["precision"], 1)
        XCTAssertEqual(metrics["office"]?["precision"], 0)
        XCTAssertEqual(metrics["fax"]?["emptyCorrect"], 1)
    }

    func testReviewFixturesHaveStableImagesAndCompleteGroundTruth() throws {
        let root = try fixtureRoot()
        let fixtures = try fixtures()
        XCTAssertEqual(Set(fixtures.map(\.id)), ["multi", "inline", "missing", "boundary", "search", "blank"])
        for fixture in fixtures {
            let data = try Data(contentsOf: root.appendingPathComponent(fixture.image))
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            XCTAssertEqual(hash, fixture.sha256, fixture.id)
            XCTAssertNotNil(UIImage(data: data), fixture.id)
            for value in fixture.contacts.mobile + fixture.contacts.office + fixture.contacts.fax + fixture.contacts.emails {
                XCTAssertTrue(fixture.rawText.contains(value), "Ground Truth value must be visible: \(fixture.id)")
            }
        }
    }

    func testMissingFieldsAndSecondaryRawTextArePreserved() throws {
        for fixture in try fixtures() {
            let draft = BusinessCardFieldParser.parse(fixture.rawText)
            XCTAssertTrue(draft.website.isEmpty, fixture.id)
            XCTAssertTrue(draft.address.isEmpty, fixture.id)
            if fixture.id == "multi" {
                XCTAssertTrue(draft.ocrRawText.contains("13800004402"))
                XCTAssertTrue(draft.ocrRawText.contains("mr.work@example.com"))
            }
        }
    }

    func testMultipleContactsReachExport() throws {
        try assertAllContactsReachExport(caseID: "multi")
    }

    func testInlineContactsReachExport() throws {
        try assertAllContactsReachExport(caseID: "inline")
    }

    func testPhoneQueriesIgnoreSeparators() throws {
        let fixture = try XCTUnwrap(fixtures().first { $0.id == "search" })
        let card = BusinessCard(draft: BusinessCardFieldParser.parse(fixture.rawText))
        for query in fixture.matchingQueries ?? [] {
            XCTAssertTrue(card.matches(query), "Equivalent phone query should match: \(query)")
        }
        XCTAssertFalse(card.matches("不存在的公司"))
    }

    func testBlankOCRIsNotAnEngineFailure() async {
        let result = await BusinessCardRecognitionPipeline.process(Data(), correct: Self.noCorrection, recognize: { _ in "" })
        XCTAssertTrue(result.rawText.isEmpty)
        XCTAssertFalse(result.didFailRecognition)
        XCTAssertTrue(result.issues.isEmpty)
    }

    func testOCRFailureRetainsStageDomainAndCode() async {
        let result = await BusinessCardRecognitionPipeline.process(Data(), correct: Self.noCorrection, recognize: { _ in
            throw NSError(domain: "RegressionOCR", code: 42)
        })
        XCTAssertTrue(result.didFailRecognition)
        XCTAssertEqual(result.issues.first?.stage, .originalOCR)
        XCTAssertEqual(result.issues.first?.domain, "RegressionOCR")
        XCTAssertEqual(result.issues.first?.code, 42)
    }

    func testCorrectionFailureRetainsDiagnosticsAndStillRecognizesOriginal() async {
        let result = await BusinessCardRecognitionPipeline.process(Data(), correct: { _ in
            throw CardPerspectiveCorrectionError.renderingFailed
        }, recognize: { _ in "Morgan Reed" })
        XCTAssertFalse(result.didFailRecognition)
        XCTAssertEqual(result.rawText, "Morgan Reed")
        XCTAssertEqual(result.selectedSource, .original)
        XCTAssertEqual(result.issues.first?.stage, .perspectiveCorrection)
    }

    func testOneOCRBranchFailureDoesNotDiscardSuccessfulOriginal() async {
        let result = await BusinessCardRecognitionPipeline.process(Data([1]), correct: Self.correctedInput, recognize: { data in
            if data == Data([2]) { throw NSError(domain: "RegressionOCR", code: 43) }
            return "Morgan Reed"
        })
        XCTAssertFalse(result.didFailRecognition)
        XCTAssertEqual(result.rawText, "Morgan Reed")
        XCTAssertEqual(result.selectedSource, .original)
        XCTAssertEqual(result.issues.map(\.stage), [.correctedOCR])
    }

    func testBothOCRBranchesFailWithDistinctEvidence() async {
        let result = await BusinessCardRecognitionPipeline.process(Data([1]), correct: Self.correctedInput, recognize: { _ in
            throw NSError(domain: "RegressionOCR", code: 44)
        })
        XCTAssertTrue(result.didFailRecognition)
        XCTAssertEqual(result.issues.map(\.stage), [.originalOCR, .correctedOCR])
    }

    func testSuccessfulBlankBranchRemainsNoTextWhenOtherBranchFails() async {
        let result = await BusinessCardRecognitionPipeline.process(Data([1]), correct: Self.correctedInput, recognize: { data in
            if data == Data([1]) { throw NSError(domain: "RegressionOCR", code: 45) }
            return ""
        })
        XCTAssertFalse(result.didFailRecognition)
        XCTAssertTrue(result.rawText.isEmpty)
        XCTAssertEqual(result.issues.count, 1)
    }

    func testEngineFailureRestoresExistingDraftInsteadOfEnteringManualMode() async throws {
        let data = imageData(.white)
        let session = CardImportSession(draft: .fixture, imageData: data, recognizeImage: { input in
            await BusinessCardRecognitionPipeline.process(input, correct: { data in
                CardImageCorrectionResult(imageData: data, didCorrectPerspective: false, quadrilateral: nil)
            }, recognize: { _ in throw NSError(domain: "RegressionOCR", code: 46) })
        })
        let outcome = await session.importImageData(imageData(.gray))
        guard case .failed = outcome else { return XCTFail("Engine errors must not be reported as noText") }
        XCTAssertEqual(session.draft, .fixture)
        XCTAssertEqual(session.imageData, data)
        XCTAssertFalse(session.isManualEntry)
    }

    func testBlankImageCanStillContinueWithManualEntry() async throws {
        let fixture = try XCTUnwrap(fixtures().first { $0.id == "blank" })
        let data = try Data(contentsOf: fixtureRoot().appendingPathComponent(fixture.image))
        let session = CardImportSession()
        let outcome = await session.importImageData(data)
        XCTAssertEqual(outcome, .noText)
        session.continueWithManualEntry()
        XCTAssertTrue(session.isManualEntry)
        XCTAssertEqual(session.draft, .empty)
        XCTAssertEqual(session.imageData, data)
    }

    func testOriginalImageSurvivesSavingCorrectedResult() async throws {
        let original = imageData(.white)
        let processed = imageData(.gray)
        let session = CardImportSession(recognizeImage: { _ in
            BusinessCardRecognitionResult(imageData: processed, rawText: "Morgan Reed", draft: .fixture,
                                          didApplyPerspectiveCorrection: true, selectedSource: .corrected,
                                          originalRawText: "Morgan Reed", correctedRawText: "Morgan Reed",
                                          issues: [], didFailRecognition: false)
        })
        let outcome = await session.importImageData(original)
        XCTAssertEqual(outcome, .ready)
        let container = try ModelContainer(for: BusinessCard.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory)
        let card = try BusinessCardPersistence.save(draft: session.draft, imageData: nil,
                                                    editingCardID: nil, in: container.mainContext, imageStore: store, assets: session.pendingAssets)
        let stored = try store.load(relativePath: card.originalImagePath)
        XCTAssertEqual(stored, original, "Original bytes must survive correction and persistence")
        XCTAssertEqual(try store.load(relativePath: card.processedImagePath), processed)
        XCTAssertTrue(card.hasVerifiedOriginal)
    }

    private func assertAllContactsReachExport(caseID: String) throws {
        let fixture = try XCTUnwrap(fixtures().first { $0.id == caseID })
        let contact = try SystemContactExporter.makeContact(from: BusinessCardFieldParser.parse(fixture.rawText))
        let numbers = contact.phoneNumbers.map { digits($0.value.stringValue) }
        let emails = contact.emailAddresses.map { $0.value as String }
        XCTAssertEqual(Set(numbers), Set((fixture.contacts.mobile + fixture.contacts.office + fixture.contacts.fax).map(digits)))
        XCTAssertEqual(Set(emails), Set(fixture.contacts.emails))
    }

    private func digits(_ text: String) -> String {
        String(text.unicodeScalars.filter(CharacterSet.decimalDigits.contains))
    }

    nonisolated private static let noCorrection: @Sendable (Data) async throws -> CardImageCorrectionResult = { data in
        CardImageCorrectionResult(imageData: data, didCorrectPerspective: false, quadrilateral: nil)
    }

    nonisolated private static let correctedInput: @Sendable (Data) async throws -> CardImageCorrectionResult = { _ in
        CardImageCorrectionResult(imageData: Data([2]), didCorrectPerspective: true, quadrilateral: nil)
    }

    private func contactMetrics(expected: ReviewFixture.Contacts, actual: BusinessCardDraft) -> [String: [String: Double]] {
        let groups = [("mobile", expected.mobile, actual.phones.filter { $0.kind == .mobile }.map(\.value)),
                      ("office", expected.office, actual.phones.filter { $0.kind == .office }.map(\.value)),
                      ("fax", expected.fax, actual.phones.filter { $0.kind == .fax }.map(\.value)),
                      ("emails", expected.emails, actual.emails.map(\.value))]
        return Dictionary(uniqueKeysWithValues: groups.map { type, expectedValues, actualValues in
            let normalize: (String) -> String = type == "emails" ? { $0.lowercased() } : digits
            let expectedSet = Set(expectedValues.map(normalize))
            let actualSet = Set(actualValues.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.map(normalize))
            let correct = Double(expectedSet.intersection(actualSet).count)
            return (type, ["correct": correct, "expected": Double(expectedSet.count), "actual": Double(actualSet.count),
                           "recall": expectedSet.isEmpty ? (actualSet.isEmpty ? 1 : 0) : correct / Double(expectedSet.count),
                           "precision": actualSet.isEmpty ? (expectedSet.isEmpty ? 1 : 0) : correct / Double(actualSet.count),
                           "emptyCorrect": expectedSet.isEmpty && actualSet.isEmpty ? 1 : 0])
        })
    }

    private func imageData(_ color: UIColor) -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 100, height: 60)).pngData { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 60))
        }
    }

    private func fixtureRoot() throws -> URL {
        try XCTUnwrap(Bundle(for: Self.self).resourceURL).appendingPathComponent("ReviewRegression")
    }

    private func fixtures() throws -> [ReviewFixture] {
        try JSONDecoder().decode(ReviewManifest.self, from: Data(contentsOf: fixtureRoot().appendingPathComponent("ground_truth.json"))).records
    }
}

private struct ReviewManifest: Decodable { let records: [ReviewFixture] }
private struct ReviewFixture: Decodable {
    let id: String
    let image: String
    let rawText: String
    let sha256: String
    let expectsText: Bool
    let contacts: Contacts
    let matchingQueries: [String]?

    struct Contacts: Decodable {
        let mobile: [String]
        let office: [String]
        let fax: [String]
        let emails: [String]
    }
}
