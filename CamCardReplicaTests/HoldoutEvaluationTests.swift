import XCTest
import CryptoKit
@testable import CamCardReplica

@MainActor
final class HoldoutEvaluationTests: XCTestCase {
    func testFrozenHoldoutEvaluationWithoutRuleTuning() async throws {
        let root = try XCTUnwrap(Bundle(for: Self.self).resourceURL).appendingPathComponent("HoldoutDataset")
        let freeze = try JSONDecoder().decode(HoldoutFreeze.self, from: Data(contentsOf: root.appendingPathComponent("freeze.json")))
        XCTAssertTrue(freeze.frozenBeforeOCR)
        for (path, expected) in freeze.files {
            XCTAssertEqual(Self.digest(try Data(contentsOf: root.appendingPathComponent(path))), expected, path)
        }
        let manifest = try JSONDecoder().decode(HoldoutManifest.self, from: Data(contentsOf: root.appendingPathComponent("ground_truth.json")))
        XCTAssertEqual(manifest.records.count, 16)
        var cases: [[String: Any]] = []
        var totals = [String: HoldoutValueScore]()
        var scalarCorrect = 0, scalarTotal = 0, ocrRecovered = 0, ocrExpected = 0, nonempty = 0, pipelineFailures = 0
        var textCasesWithNonemptyOCR = 0, blankFalsePositives = 0
        for fixture in manifest.records {
            let data = try Data(contentsOf: root.appendingPathComponent(fixture.image))
            XCTAssertEqual(Self.digest(data), fixture.sha256)
            let start = ContinuousClock.now
            let result = await BusinessCardRecognitionPipeline.process(data)
            let duration = start.duration(to: .now)
            let milliseconds = Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
            if !result.rawText.isEmpty {
                nonempty += 1
                if fixture.expectsText { textCasesWithNonemptyOCR += 1 } else { blankFalsePositives += 1 }
            }
            if result.didFailRecognition { pipelineFailures += 1 }
            XCTAssertFalse(result.didFailRecognition, fixture.id)
            let actual = result.draft
            var scalarResults: [String: Any] = [:]
            let fields = [("name", fixture.expected.name, actual.name), ("company", fixture.expected.company, actual.company),
                          ("jobTitle", fixture.expected.jobTitle, actual.jobTitle), ("website", fixture.expected.website, actual.website),
                          ("address", fixture.expected.address, actual.address)]
            for (key, expected, value) in fields {
                let correct = Self.normalize(expected, type: key) == Self.normalize(value, type: key)
                scalarTotal += 1
                if correct { scalarCorrect += 1 }
                scalarResults[key] = ["expected": expected, "actual": value, "matched": correct]
            }
            let expectedGroups = Self.groups(fixture.expected)
            let actualGroups = Self.groups(actual)
            var groupResults: [String: Any] = [:]
            for key in ["mobile", "office", "fax", "emails", "allPhones"] {
                let score = Self.score(expectedGroups[key] ?? [], actualGroups[key] ?? [], type: key)
                totals[key, default: HoldoutValueScore()] += score
                groupResults[key] = score.json
            }
            for (type, value) in fields.map({ ($0.0, $0.1) }) + fixture.expected.phones.map({ ("allPhones", $0.value) }) + fixture.expected.emails.map({ ("emails", $0.value) }) where !value.isEmpty {
                ocrExpected += 1
                if Self.normalize(result.rawText, type: type).contains(Self.normalize(value, type: type)) { ocrRecovered += 1 }
            }
            let encoder = JSONEncoder()
            let automatic = try JSONSerialization.jsonObject(with: encoder.encode(actual))
            cases.append([
                "id": fixture.id, "inputSHA256": fixture.sha256, "language": fixture.language,
                "layout": fixture.layout, "interference": fixture.interference, "durationMilliseconds": milliseconds,
                "expectsText": fixture.expectsText, "recognizedText": result.rawText,
                "originalRecognizedText": result.originalRawText, "correctedRecognizedText": result.correctedRawText,
                "selectedSource": result.selectedSource.rawValue, "automaticFields": automatic,
                "scalarFields": scalarResults, "valueMetrics": groupResults,
                "issues": try JSONSerialization.jsonObject(with: encoder.encode(result.issues)),
                "manualReview": ["status": "notPerformed", "changes": []] as [String: Any],
                "finalConfirmedContact": NSNull(),
                "originalComparison": ["status": "notMeasured", "reason": "Teacher-locked same-iPhone reference unavailable"]
            ])
        }
        let report: [String: Any] = [
            "dataset": "HoldoutDataset 1.0.0", "evaluatedAt": ISO8601DateFormatter().string(from: .now), "freezeDate": "2026-12-09", "cases": cases,
            "frozenBeforeFirstOCR": true, "usedForTuning": false,
            "performanceIsMeasurementNotAcceptanceGate": true,
            "normalization": "Scalar values: lowercase/no whitespace; website: also remove scheme/www/trailing slash. Phone: digits. Email: lowercase/no whitespace. Email kind is not scored without printed type labels.",
            "summary": ["cases": cases.count, "nonemptyOCR": nonempty, "expectedTextCases": 14,
                        "textCasesWithNonemptyOCR": textCasesWithNonemptyOCR, "blankFalsePositives": blankFalsePositives,
                        "pipelineFailures": pipelineFailures, "scalarCorrect": scalarCorrect, "scalarTotal": scalarTotal,
                        "ocrValuesRecovered": ocrRecovered, "ocrValuesExpected": ocrExpected,
                        "contactValues": totals.mapValues(\.json)] as [String: Any]
        ]
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = "holdout-evaluation.json"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testValueScoringPenalizesLostExtraAndMisclassifiedValues() {
        XCTAssertEqual(Self.score(["13801", "13802"], ["13801"], type: "mobile").recall, 0.5)
        XCTAssertEqual(Self.score(["a@example.com"], ["a@example.com", "b@example.com"], type: "emails").precision, 0.5)
        var expected = BusinessCardDraft.empty, actual = BusinessCardDraft.empty
        expected.phones = [.init(kind: .mobile, value: "13801")]
        actual.phones = [.init(kind: .office, value: "13801")]
        XCTAssertEqual(Self.score(Self.groups(expected)["mobile"]!, Self.groups(actual)["mobile"]!, type: "mobile").correct, 0)
        XCTAssertEqual(Self.score([], [], type: "emails").emptyCorrect, 1)
    }

    private static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    private static func normalize(_ value: String, type: String) -> String {
        if ["mobile", "office", "fax", "allPhones"].contains(type) { return String(value.filter(\.isNumber)) }
        var text = value.lowercased().filter { !$0.isWhitespace }
        if type == "website" {
            for prefix in ["https://", "http://", "www."] where text.hasPrefix(prefix) { text.removeFirst(prefix.count) }
            while text.hasSuffix("/") { text.removeLast() }
        }
        return text
    }
    private static func score(_ expected: [String], _ actual: [String], type: String) -> HoldoutValueScore {
        let e = Set(expected.map { normalize($0, type: type) }.filter { !$0.isEmpty })
        let a = Set(actual.map { normalize($0, type: type) }.filter { !$0.isEmpty })
        return HoldoutValueScore(correct: e.intersection(a).count, expected: e.count, actual: a.count, emptyCorrect: e.isEmpty && a.isEmpty ? 1 : 0)
    }
    private static func groups(_ draft: BusinessCardDraft) -> [String: [String]] {
        ["mobile": draft.phones.filter { $0.kind == .mobile }.map(\.value), "office": draft.phones.filter { $0.kind == .office }.map(\.value),
         "fax": draft.phones.filter { $0.kind == .fax }.map(\.value), "emails": draft.emails.map(\.value), "allPhones": draft.phones.map(\.value)]
    }
    private static func groups(_ expected: HoldoutExpected) -> [String: [String]] {
        ["mobile": expected.phones.filter { $0.kind == "mobile" }.map(\.value), "office": expected.phones.filter { $0.kind == "office" }.map(\.value),
         "fax": expected.phones.filter { $0.kind == "fax" }.map(\.value), "emails": expected.emails.map(\.value), "allPhones": expected.phones.map(\.value)]
    }
}

private struct HoldoutFreeze: Decodable { let frozenBeforeOCR: Bool; let files: [String: String] }
private struct HoldoutManifest: Decodable { let records: [HoldoutFixture] }
private struct HoldoutFixture: Decodable {
    let id: String, image: String, sha256: String, language: String, layout: String, interference: String
    let expectsText: Bool
    let expected: HoldoutExpected
}
private struct HoldoutExpected: Decodable {
    struct Value: Decodable { let kind: String; let value: String }
    let name: String, company: String, jobTitle: String, website: String, address: String
    let phones: [Value], emails: [Value]
}
private struct HoldoutValueScore {
    var correct = 0, expected = 0, actual = 0, emptyCorrect = 0
    var recall: Double { expected == 0 ? (actual == 0 ? 1 : 0) : Double(correct) / Double(expected) }
    var precision: Double { actual == 0 ? (expected == 0 ? 1 : 0) : Double(correct) / Double(actual) }
    var json: [String: Any] { ["correct": correct, "expected": expected, "actual": actual, "emptyCorrect": emptyCorrect, "recall": recall, "precision": precision] }
    static func += (lhs: inout Self, rhs: Self) { lhs.correct += rhs.correct; lhs.expected += rhs.expected; lhs.actual += rhs.actual; lhs.emptyCorrect += rhs.emptyCorrect }
}
