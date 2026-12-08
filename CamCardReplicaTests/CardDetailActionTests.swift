import XCTest
import UIKit
@testable import CamCardReplica

@MainActor
final class CardDetailActionTests: XCTestCase {
    func testPhoneFormattingAndDialCharactersAreEncodedWithoutURLInjection() throws {
        let number = CardContactAction(kind: .phone, value: " +86 (021) 5555-0102 ")
        XCTAssertEqual(number.url?.scheme, "tel")
        XCTAssertEqual(number.url?.path, "+8602155550102")
        let service = try XCTUnwrap(CardContactAction(kind: .phone, value: "*123#").url)
        XCTAssertNil(service.fragment)
        XCTAssertEqual(service.path, "*123#")
        for bad in ["", "   ", "call me", "138;phone-context=evil", "138?x=1", "138+2", "++138", "138\n456"] {
            XCTAssertNil(CardContactAction(kind: .phone, value: bad).url, bad)
        }
    }

    func testEmailPreservesPlusAndEscapesQueryFragmentAndPercent() throws {
        for email in ["person+work@example.com", "a?b#c%20@example.com", "first.last@example.com"] {
            let url = try XCTUnwrap(CardContactAction(kind: .email, value: email).url)
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(components.scheme, "mailto")
            XCTAssertEqual(components.path, email)
            XCTAssertNil(components.query)
            XCTAssertNil(components.fragment)
        }
        for bad in ["", "missing-at", "a@@example.com", "a b@example.com", "a@example.com\r\nBcc:x@example.com", "Display <a@example.com>"] {
            XCTAssertNil(CardContactAction(kind: .email, value: bad).url)
        }
    }

    func testWebsiteAddsHTTPSAndKeepsHTTPPathQueryAndLongUnicodeValues() throws {
        XCTAssertEqual(CardContactAction(kind: .website, value: " example.com ").url?.absoluteString, "https://example.com")
        XCTAssertEqual(CardContactAction(kind: .website, value: "example.com:8080/path").url?.port, 8080)
        let original = "http://example.com/名片?q=a%26b#team"
        let url = try XCTUnwrap(CardContactAction(kind: .website, value: original).url)
        XCTAssertEqual(url.scheme, "http")
        XCTAssertEqual(url.path, "/名片")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "a&b")
        let long = "https://example.com/" + String(repeating: "long-path/", count: 200)
        XCTAssertEqual(CardContactAction(kind: .website, value: long).url?.absoluteString, long)
        for bad in ["", "https://", "javascript:alert(1)", "data:text/plain,hello", "file:///tmp/card", "ftp://example.com", "//example.com", "https://user:pass@example.com", "https://bad host.com", "https://example.com/\nother"] {
            XCTAssertNil(CardContactAction(kind: .website, value: bad).url, bad)
        }
    }

    func testMapAddressIsOneEncodedQueryWithoutExtraParameters() throws {
        let address = "上海市示例路 88 号 & #2 + East?ll=0,0"
        let url = try XCTUnwrap(CardContactAction(kind: .address, value: address).url)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(url.host, "maps.apple.com")
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "q", value: address)])
        XCTAssertTrue(url.absoluteString.contains("%2B"))
        XCTAssertNil(url.fragment)
        XCTAssertNil(CardContactAction(kind: .address, value: " \n ").url)
    }

    func testDispatcherOnlyHandsOffValidatedUserActionAndDoesNotClaimSuccess() async {
        var opened: [URL] = []
        let action = CardContactAction(kind: .website, value: "example.com")
        let failure = await CardContactActionDispatcher.perform(action, isSimulator: false) { url in
            opened.append(url)
            return true
        }
        XCTAssertNil(failure)
        XCTAssertEqual(opened, [action.url!])
        let invalid = await CardContactActionDispatcher.perform(.init(kind: .website, value: "javascript:alert(1)"), isSimulator: false) { _ in
            XCTFail("Invalid input must never reach the system opener"); return true
        }
        XCTAssertNotNil(invalid)
        let unavailable = await CardContactActionDispatcher.perform(action, isSimulator: false) { _ in false }
        XCTAssertEqual(unavailable?.action.value, "example.com")
        XCTAssertTrue(unavailable?.message.contains("复制") == true)
    }

    func testSimulatorPhoneNeverClaimsItMadeACallAndOfficeOnlyNumberWorksOnDevice() async {
        let office = CardContactAction(kind: .phone, value: "021-5555-0102")
        let failure = await CardContactActionDispatcher.perform(office, isSimulator: true) { _ in
            XCTFail("Simulator cannot place a call"); return true
        }
        XCTAssertTrue(failure?.message.contains("模拟器") == true)
        var opened: URL?
        let deviceFailure = await CardContactActionDispatcher.perform(office, isSimulator: false) { opened = $0; return true }
        XCTAssertNil(deviceFailure)
        XCTAssertEqual(opened?.absoluteString, "tel:02155550102")
    }

    func testKnownAndLegacyImageRolesAreHonestAndDeduplicateRetainedPaths() {
        let card = BusinessCard(originalImagePath: "CardImages/old.jpg", draft: .fixture)
        card.legacyImagePath = card.originalImagePath
        XCTAssertEqual(CardDetailImageReference.references(for: card).map(\.role), [.retained])
        card.hasVerifiedOriginal = true
        card.originalImagePath = "CardImages/original.jpg"
        card.processedImagePath = "CardImages/processed.jpg"
        XCTAssertEqual(CardDetailImageReference.references(for: card).map(\.role), [.original, .processed, .retained])
        card.hasVerifiedOriginal = false
        XCTAssertEqual(CardDetailImageReference.references(for: card).map(\.role), [.retained, .processed, .additionalRetained])
    }

    func testGalleryLoadsAvailableImageEvenWhenOthersAreMissingCorruptOrInvalid() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory)
        let bytes = UIGraphicsImageRenderer(size: CGSize(width: 80, height: 40)).pngData {
            UIColor.blue.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 80, height: 40))
        }
        let valid = try store.save(bytes, for: UUID())
        let corrupt = try store.save(Data("corrupt".utf8), for: UUID())
        let references: [CardDetailImageReference] = [
            .init(role: .original, path: "CardImages/missing.jpg"),
            .init(role: .processed, path: valid),
            .init(role: .retained, path: corrupt),
            .init(role: .retained, path: "../outside.jpg")
        ]
        let loaded = await CardDetailImages.load(references, store: store)
        XCTAssertNil(loaded[0].data)
        XCTAssertEqual(loaded[1].data, bytes)
        XCTAssertNil(loaded[2].data)
        XCTAssertNil(loaded[3].data)
        let empty = await CardDetailImages.load([], store: store)
        XCTAssertTrue(empty.isEmpty)
    }
}
