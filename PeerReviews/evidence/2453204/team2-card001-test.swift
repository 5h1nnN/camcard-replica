import Foundation
import Testing
import UIKit
@testable import BusinessCardScanner

@MainActor
struct PeerReviewCard001Tests {
    @Test func datasetCard001Image() async throws {
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "card_001", withExtension: "png"))
        let data = try Data(contentsOf: url)
        let image = try #require(UIImage(data: data)?.cgImage)
        let ocr = try await VisionOCRService().recognize(image: image)
        let parsed = BusinessCardFieldParser().parse(ocr)
        #expect(parsed[.name] == "林晓")
        #expect(parsed[.company] == "星河示例科技")
        #expect(parsed[.jobTitle] == "产品经理")
        #expect(parsed[.mobile] == "+86 138 0000 0001")
        #expect(parsed[.fax] == "021-5556-1001")
        #expect(parsed[.email] == "user01@example.com")
        #expect(parsed[.website] == "www.example.com/card-01")
        #expect(parsed[.address] == "示例市创新路 11 号")
    }
}

private final class BundleMarker {}
