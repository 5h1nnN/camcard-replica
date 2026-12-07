import Foundation
import XCTest
@testable import CamCardRepl

final class PeerReviewCard001Tests: XCTestCase {
    func testDatasetCard001Image() async throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "card_001", withExtension: "png"))
        let data = try Data(contentsOf: url)
        let state = try await VisionOCRRecognizer().recognizeText(in: data)
        guard case .text(let recognized) = state else {
            XCTFail("OCR state: \(state)")
            return
        }
        let result = await TagFieldExtractor().extract(rawText: recognized.rawText, lines: recognized.lines)
        print("PEER_CARD_001_OCR=\(recognized.rawText)")
        for field in ExtractionField.allCases {
            print("PEER_CARD_001_\(field)=\(result.value(for: field) ?? "<nil>")")
        }
        XCTAssertFalse(recognized.rawText.isEmpty)
        XCTAssertEqual(result.value(for: .name), "林晓")
        XCTAssertEqual(result.value(for: .company), "星河示例科技")
        XCTAssertEqual(result.value(for: .jobTitle), "产品经理")
        XCTAssertEqual(result.value(for: .mobilePhone), "+86 138 0000 0001")
        XCTAssertEqual(result.value(for: .fax), "021-5556-1001")
        XCTAssertEqual(result.value(for: .email), "user01@example.com")
        XCTAssertEqual(result.value(for: .website), "www.example.com/card-01")
        XCTAssertEqual(result.value(for: .address), "示例市创新路 11 号")
    }
}
