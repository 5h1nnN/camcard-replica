import Foundation
import Testing
@testable import CamCardReplica

@MainActor
struct PeerReviewCard001Tests {
    @Test func datasetCard001Image() async throws {
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "card_001", withExtension: "png"))
        let data = try Data(contentsOf: url)
        let ocr = try await SystemCardTextRecognizer().recognizeText(in: data)
        let parsed = RuleBasedBusinessCardFieldParser().parse(ocr)
        #expect(parsed.fields.name == "林晓")
        #expect(parsed.fields.company == "星河示例科技")
        #expect(parsed.fields.jobTitle == "产品经理")
        #expect(parsed.fields.phones.contains(PhoneNumber(kind: .mobile, number: "+86 138 0000 0001")))
        #expect(parsed.fields.phones.contains(PhoneNumber(kind: .fax, number: "021-5556-1001")))
        #expect(parsed.fields.emails.contains(EmailAddress(address: "user01@example.com")))
        #expect(parsed.fields.website == "www.example.com/card-01")
        #expect(parsed.fields.address == "示例市创新路 11 号")
    }
}

private final class BundleMarker {}
