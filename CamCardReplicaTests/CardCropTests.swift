import XCTest
import SwiftData
import UIKit
import ImageIO
@testable import CamCardReplica

@MainActor
final class CardCropTests: XCTestCase {
    func testAspectFitCoordinateRoundTripAndLetterbox() {
        let rect = CardCropGeometry.fittedRect(imageSize: CGSize(width: 1000, height: 500), canvasSize: CGSize(width: 400, height: 600))
        XCTAssertEqual(rect, CGRect(x: 0, y: 200, width: 400, height: 200))
        let point = CGPoint(x: 0.23, y: 0.84)
        let screen = CardCropGeometry.viewPoint(point, in: rect)
        let restored = CardCropGeometry.imagePoint(screen, in: rect)
        XCTAssertEqual(restored.x, point.x, accuracy: 0.0001)
        XCTAssertEqual(restored.y, point.y, accuracy: 0.0001)
        XCTAssertEqual(CardCropGeometry.imagePoint(CGPoint(x: -30, y: -50), in: rect), CGPoint(x: 0, y: 1))
    }

    func testCrossedOutOfBoundsAndDegenerateCornersAreRejected() throws {
        let full = CardCropGeometry.fullImage
        XCTAssertTrue(CardCropGeometry.isValid(full))
        for invalid in [
            CardCropGeometry.replacing(0, with: CGPoint(x: 1.2, y: 1), in: full),
            CardCropGeometry.replacing(0, with: CGPoint(x: 1, y: 0), in: full),
            CardCropGeometry.replacing(1, with: full.topLeft, in: full),
            CardCropGeometry.replacing(0, with: CGPoint(x: CGFloat.nan, y: 0), in: full)
        ] {
            XCTAssertFalse(CardCropGeometry.isValid(invalid))
            XCTAssertThrowsError(try CardPerspectiveCorrector.correctedImage(in: image(.white), quadrilateral: invalid))
        }
    }

    func testRotationAndEXIFAreNormalizedWithoutChangingOriginalBytes() throws {
        let source = image(.red)
        let rotated = try CardPerspectiveCorrector.preparedImage(source, quarterTurns: 1)
        let size = try XCTUnwrap(UIImage(data: rotated)).size
        XCTAssertEqual(size, CGSize(width: 120, height: 240))
        XCTAssertEqual(try XCTUnwrap(UIImage(data: CardPerspectiveCorrector.preparedImage(source, quarterTurns: 4))).size,
                       CGSize(width: 240, height: 120))
        let cgImage = try XCTUnwrap(UIImage(data: source)?.cgImage)
        let exifData = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(exifData, "public.jpeg" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, cgImage, [kCGImagePropertyOrientation: 6] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let upright = try CardPerspectiveCorrector.preparedImage(exifData as Data, quarterTurns: 0)
        XCTAssertEqual(try XCTUnwrap(UIImage(data: upright)).size, CGSize(width: 120, height: 240))
        XCTAssertEqual(try XCTUnwrap(UIImage(data: source)).size, CGSize(width: 240, height: 120))
    }

    func testEditorSupportsRotationResetWholeImageAndValidDragging() async throws {
        let data = image(.white)
        let editor = CardCropEditorModel(input: CardCropInput(sourceData: data, isVerifiedOriginal: true))
        try await editor.prepare()
        editor.keepWholeImage()
        let whole = try await editor.selection()
        XCTAssertNil(whole.processing.quadrilateral)
        XCTAssertEqual(whole.processedData, data)
        editor.moveCorner(0, to: CGPoint(x: 0.1, y: 0.9))
        XCTAssertEqual(editor.quadrilateral.topLeft, CGPoint(x: 0.1, y: 0.9))
        let before = editor.quadrilateral
        editor.moveCorner(0, to: CGPoint(x: 1, y: 0))
        XCTAssertEqual(editor.quadrilateral, before)
        editor.reset()
        XCTAssertTrue(CardCropGeometry.isValid(editor.quadrilateral))
        try await editor.rotate()
        XCTAssertEqual(editor.quarterTurns, 1)
        XCTAssertEqual(try XCTUnwrap(editor.displayData.flatMap(UIImage.init(data:))).size, CGSize(width: 120, height: 240))
    }

    func testStagingAndPreviewDoNotRecognizeOrMutateDraftUntilConfirmed() async throws {
        let calls = CallCounter()
        let source = image(.white)
        let session = CardImportSession(recognizeConfirmedImage: { data in
            calls.increment()
            return Self.recognition(data, name: "New automatic name")
        })
        let initial = session.draft
        let input = try session.stageImageData(source)
        let editor = CardCropEditorModel(input: input)
        try await editor.prepare()
        editor.keepWholeImage()
        let selection = try await editor.selection()
        XCTAssertEqual(calls.count, 0)
        XCTAssertEqual(session.draft, initial)
        let proposal = try await session.proposal(for: selection)
        XCTAssertEqual(calls.count, 1)
        XCTAssertNil(session.pendingAssets)
        XCTAssertEqual(session.draft, initial)
        XCTAssertEqual(session.accept(proposal, replacingFields: true), .ready)
        XCTAssertEqual(session.originalImageData, source)
        XCTAssertEqual(session.draft.name, "New automatic name")
        XCTAssertNotNil(session.initialRecognition)
    }

    func testConfirmedRecognitionUsesExactlyTheChosenImageEvenIfEmpty() async throws {
        let cropped = image(.gray)
        let result = await BusinessCardRecognitionPipeline.recognizeConfirmed(cropped, recognize: { data in
            XCTAssertEqual(data, cropped)
            return ""
        })
        XCTAssertEqual(result.imageData, cropped)
        XCTAssertTrue(result.rawText.isEmpty)
        XCTAssertFalse(result.didFailRecognition)
        XCTAssertEqual(result.selectedSource, .manualCrop)
    }

    func testRecropPreviewCancelAndKeepFieldsPreserveManualValuesAndInitialSnapshot() async throws {
        let source = image(.white), processed = image(.gray)
        let first = snapshot("Initial automatic")
        let card = BusinessCard(draft: first.fields)
        card.hasVerifiedOriginal = true
        card.initialRecognitionData = try JSONEncoder().encode(first)
        let session = CardImportSession(recognizeConfirmedImage: { Self.recognition($0, name: "New automatic") })
        session.prepareForEditing(card, imageData: source)
        session.draft.name = "Manual name"
        session.draft.notes = "Manual note"
        session.draft.emails.append(CardEmail(value: "manual@example.com"))
        let manual = session.draft
        let selection = CardCropSelection(input: CardCropInput(sourceData: source, isVerifiedOriginal: true),
                                           processedData: processed, processing: metadata)
        let proposal = try await session.proposal(for: selection)
        XCTAssertEqual(session.draft, manual)
        XCTAssertEqual(session.imageData, source)
        XCTAssertNil(session.pendingAssets) // Discarding the proposal cancels without publishing anything.
        session.accept(proposal, replacingFields: false)
        XCTAssertEqual(session.draft, manual)
        XCTAssertEqual(session.initialRecognition, first)
        XCTAssertEqual(session.latestRecognition?.fields.name, "New automatic")
        XCTAssertEqual(session.processedImageData, processed)
        session.accept(proposal, replacingFields: true)
        XCTAssertEqual(session.draft.name, "New automatic")
        XCTAssertEqual(session.draft.notes, "Manual note")
        XCTAssertEqual(session.initialRecognition, first)
    }

    func testFailedRecropDoesNotPublishImagesOrFields() async throws {
        let session = CardImportSession(imageData: image(.white), recognizeConfirmedImage: { data in
            await BusinessCardRecognitionPipeline.recognizeConfirmed(data, recognize: { _ in
                throw NSError(domain: "CropTest", code: 1)
            })
        })
        let before = session.draft, beforeImage = session.imageData
        let selection = CardCropSelection(input: CardCropInput(sourceData: image(.gray), isVerifiedOriginal: true),
                                           processedData: image(.gray), processing: metadata)
        do { _ = try await session.proposal(for: selection); XCTFail("Expected recognition failure") }
        catch { XCTAssertEqual(session.draft, before); XCTAssertEqual(session.imageData, beforeImage) }
        XCTAssertNil(session.pendingAssets)
    }

    func testBothImagesAndIndependentAutomaticSnapshotsSurviveFileStoreRestart() throws {
        let directory = try directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("images.store")
        let store = CardImageStore(baseDirectory: directory)
        let original = image(.white), processed = image(.gray), automatic = snapshot("Automatic")
        let assets = CardImageAssets(originalData: original, processedData: processed, processing: metadata,
                                     initialRecognition: automatic, latestRecognition: automatic)
        var final = automatic.fields
        final.name = "Manual"
        try autoreleasepool {
            let schema = Schema([BusinessCard.self])
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration("R2", schema: schema, url: url))
            let card = try BusinessCardPersistence.save(draft: final, imageData: nil, editingCardID: nil,
                                                        in: container.mainContext, imageStore: store, assets: assets)
            XCTAssertNotEqual(card.originalImagePath, card.processedImagePath)
        }
        try autoreleasepool {
            let schema = Schema([BusinessCard.self])
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration("R2", schema: schema, url: url))
            let card = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<BusinessCard>()).first)
            XCTAssertEqual(try store.load(relativePath: card.originalImagePath), original)
            XCTAssertEqual(try store.load(relativePath: card.processedImagePath), processed)
            XCTAssertEqual(card.name, "Manual")
            XCTAssertEqual(card.initialRecognition?.fields.name, "Automatic")
            XCTAssertEqual(card.latestRecognition?.fields.name, "Automatic")
            XCTAssertEqual(card.imageProcessing, metadata)
            XCTAssertTrue(card.hasVerifiedOriginal)
        }
    }

    func testPartialFileWriteFailureLeavesOldImagesAndDatabaseUntouched() throws {
        let directory = try directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory)
        let container = try memoryContainer()
        let card = try BusinessCardPersistence.save(draft: .fixture, imageData: image(.white), editingCardID: nil,
                                                    in: container.mainContext, imageStore: store)
        let oldPath = card.originalImagePath, before = try files(directory)
        let failingStore = CardImageStore(baseDirectory: directory, writeData: { data, url in
            try data.write(to: url)
            if url.lastPathComponent.contains("-processed-") { throw NSError(domain: "DiskFullProbe", code: 2) }
        })
        var draft = card.draft; draft.name = "Must not commit"
        XCTAssertThrowsError(try BusinessCardPersistence.save(draft: draft, imageData: nil, editingCardID: card.id,
                                                             in: container.mainContext, imageStore: failingStore,
                                                             assets: assets(.gray)))
        XCTAssertEqual(card.name, BusinessCardDraft.fixture.name)
        XCTAssertEqual(card.originalImagePath, oldPath)
        XCTAssertEqual(try files(directory), before)
        XCTAssertEqual(try store.load(relativePath: oldPath), image(.white))
    }

    func testDatabaseCommitFailureRollsBackNewReferencesAndCleansOnlyNewFiles() throws {
        let directory = try directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory), container = try memoryContainer()
        let card = try BusinessCardPersistence.save(draft: .fixture, imageData: image(.white), editingCardID: nil,
                                                    in: container.mainContext, imageStore: store)
        let originalPath = card.originalImagePath, processedPath = card.processedImagePath, before = try files(directory)
        var draft = card.draft; draft.name = "Uncommitted"
        XCTAssertThrowsError(try BusinessCardPersistence.save(draft: draft, imageData: nil, editingCardID: card.id,
                                                             in: container.mainContext, imageStore: store, assets: assets(.gray),
                                                             commit: { _ in throw NSError(domain: "CommitProbe", code: 3) }))
        XCTAssertEqual(card.originalImagePath, originalPath)
        XCTAssertEqual(card.processedImagePath, processedPath)
        XCTAssertEqual(card.name, BusinessCardDraft.fixture.name)
        XCTAssertEqual(try files(directory), before)
        XCTAssertThrowsError(try BusinessCardPersistence.save(draft: .fixture, imageData: nil, editingCardID: nil,
                                                             in: container.mainContext, imageStore: store, assets: assets(.gray),
                                                             commit: { _ in throw NSError(domain: "CommitProbe", code: 4) }))
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<BusinessCard>()).count, 1)
        XCTAssertEqual(try files(directory), before)
    }

    func testSuccessfulReplacementCleansOldProcessedFileButKeepsOriginal() throws {
        let directory = try directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory), container = try memoryContainer()
        let card = try BusinessCardPersistence.save(draft: .fixture, imageData: image(.white), editingCardID: nil,
                                                    in: container.mainContext, imageStore: store)
        let originalPath = card.originalImagePath, oldProcessed = card.processedImagePath
        let update = CardImageAssets(originalData: image(.white), processedData: image(.gray), processing: metadata,
                                     initialRecognition: nil, latestRecognition: snapshot("Recropped"))
        _ = try BusinessCardPersistence.save(draft: card.draft, imageData: nil, editingCardID: card.id,
                                             in: container.mainContext, imageStore: store, assets: update)
        XCTAssertEqual(card.originalImagePath, originalPath)
        XCTAssertNil(try store.load(relativePath: oldProcessed))
        XCTAssertNotEqual(card.processedImagePath, oldProcessed)
        XCTAssertEqual(try store.load(relativePath: originalPath), image(.white))
    }

    func testLegacyImageIsNotPromotedOrGivenAFakeInitialSnapshot() throws {
        let directory = try directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory), container = try memoryContainer()
        let legacyPath = try store.save(image(.white), for: UUID())
        let card = BusinessCard(originalImagePath: legacyPath, draft: .fixture)
        container.mainContext.insert(card)
        try container.mainContext.save()
        let session = CardImportSession()
        session.prepareForEditing(card, imageData: image(.white))
        XCTAssertNil(session.originalImageData)
        XCTAssertFalse(try XCTUnwrap(session.cropInput).isVerifiedOriginal)
        let recrop = CardImageAssets(originalData: nil, processedData: image(.gray), processing: metadata,
                                     initialRecognition: snapshot("Not historical"), latestRecognition: snapshot("New recognition"))
        _ = try BusinessCardPersistence.save(draft: card.draft, imageData: nil, editingCardID: card.id,
                                             in: container.mainContext, imageStore: store, assets: recrop)
        XCTAssertFalse(card.hasVerifiedOriginal)
        XCTAssertNil(card.initialRecognition)
        XCTAssertEqual(card.originalImagePath, legacyPath)
        _ = try BusinessCardPersistence.save(draft: card.draft, imageData: nil, editingCardID: card.id,
                                             in: container.mainContext, imageStore: store, assets: assets(.gray))
        XCTAssertTrue(card.hasVerifiedOriginal)
        XCTAssertEqual(card.legacyImagePath, legacyPath)
        XCTAssertNotNil(try store.load(relativePath: legacyPath))
        XCTAssertNil(card.initialRecognition)
        try BusinessCardPersistence.delete(card, in: container.mainContext, imageStore: store)
        XCTAssertTrue(try files(directory).isEmpty)
    }

    func testMissingOriginalUsesRetainedBasisWithoutDoubleRotationOrLosingIt() throws {
        let directory = try directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CardImageStore(baseDirectory: directory), container = try memoryContainer()
        let basis = image(.white), processed = image(.gray)
        let card = BusinessCard(originalImagePath: "CardImages/missing.png", draft: .fixture)
        card.hasVerifiedOriginal = true
        card.processedImagePath = try store.save(basis, for: card.id, role: .processed)
        card.imageProcessingData = try JSONEncoder().encode(metadata)
        container.mainContext.insert(card)
        try container.mainContext.save()
        let session = CardImportSession()
        session.prepareForEditing(card, imageData: nil, processedImageData: basis)
        let input = try XCTUnwrap(session.cropInput)
        XCTAssertFalse(input.isVerifiedOriginal)
        XCTAssertNil(input.processing, "A fallback processed image must not be rotated a second time")
        let processing = CardImageProcessing(quarterTurns: 0, quadrilateral: CardCropGeometry.fullImage, source: .manualCrop)
        let selection = CardCropSelection(input: input, processedData: processed, processing: processing)
        session.accept(CardCropProposal(selection: selection, recognition: Self.recognition(processed, name: "New"), snapshot: snapshot("New")), replacingFields: false)
        _ = try BusinessCardPersistence.save(draft: session.draft, imageData: nil, editingCardID: card.id,
                                             in: container.mainContext, imageStore: store, assets: session.pendingAssets)
        XCTAssertNil(try store.load(relativePath: card.originalImagePath))
        XCTAssertEqual(try store.load(relativePath: card.legacyImagePath), basis)
        XCTAssertEqual(try store.load(relativePath: card.processedImagePath), processed)
    }

    func testR1FileStoreWithMultipleValuesUpgradesWithoutInventingOriginalOrSnapshot() throws {
        let directory = try directory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("r1.store")
        let store = CardImageStore(baseDirectory: directory)
        let source = image(.white), id = UUID()
        let path = try store.save(source, for: id)
        var draft = BusinessCardDraft.fixture
        draft.phones.append(CardPhone(kind: .mobile, value: "13800004402"))
        draft.emails.append(CardEmail(kind: .personal, value: "r1@example.com"))
        draft.notes = "R1 manual note"
        try autoreleasepool {
            let schema = Schema([LegacyImageSchema.BusinessCard.self, CardGroup.self])
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration("R1", schema: schema, url: url))
            container.mainContext.insert(LegacyImageSchema.BusinessCard(id: id, path: path, draft: draft))
            try container.mainContext.save()
        }
        try autoreleasepool {
            let schema = Schema([BusinessCard.self, CardGroup.self])
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration("R1", schema: schema, url: url))
            let card = try XCTUnwrap(container.mainContext.fetch(FetchDescriptor<BusinessCard>()).first)
            XCTAssertEqual(try CardContactMigration.materializeLegacyContacts(in: container.mainContext), 0)
            XCTAssertEqual(card.id, id)
            XCTAssertEqual(card.draft, draft)
            XCTAssertFalse(card.hasVerifiedOriginal)
            XCTAssertNil(card.processedImagePath)
            XCTAssertNil(card.initialRecognition)
            XCTAssertNil(card.latestRecognition)
            XCTAssertEqual(card.systemContactIdentifier, "r1-contact-binding")
            XCTAssertEqual(card.createdAt, Date(timeIntervalSince1970: 100))
            XCTAssertEqual(card.updatedAt, Date(timeIntervalSince1970: 200))
            XCTAssertEqual(try store.load(relativePath: card.originalImagePath), source)
        }
    }

    func testNewCaptureStartsItsOwnSnapshotOnlyAfterConfirmation() async throws {
        let card = BusinessCard(draft: .fixture)
        card.hasVerifiedOriginal = true
        card.initialRecognitionData = try JSONEncoder().encode(snapshot("Previous card"))
        let session = CardImportSession(recognizeConfirmedImage: { Self.recognition($0, name: "Next card") })
        session.prepareForEditing(card, imageData: image(.white))
        let nextImage = image(.gray)
        let selection = CardCropSelection(input: CardCropInput(sourceData: nextImage, isVerifiedOriginal: true),
                                           processedData: nextImage, processing: metadata)
        let candidate = try await session.proposal(for: selection)
        XCTAssertEqual(session.initialRecognition?.fields.name, "Previous card")
        XCTAssertEqual(session.editingCardID, card.id)
        session.accept(candidate, replacingFields: true, startingNewImport: true)
        XCTAssertNil(session.editingCardID)
        XCTAssertEqual(session.initialRecognition?.fields.name, "Next card")
        XCTAssertEqual(session.originalImageData, nextImage)
        XCTAssertNil(session.legacyImageData)
        let unsaved = CardImportSession()
        unsaved.draft.notes = "Unsaved manual note"
        unsaved.accept(candidate, replacingFields: true)
        XCTAssertEqual(unsaved.draft.notes, "Unsaved manual note")
        unsaved.accept(candidate, replacingFields: true, startingNewImport: true)
        XCTAssertTrue(unsaved.draft.notes.isEmpty)
    }

    private var metadata: CardImageProcessing {
        CardImageProcessing(quarterTurns: 1, quadrilateral: CardCropGeometry.fullImage, source: .manualCrop)
    }

    private func snapshot(_ name: String) -> CardRecognitionSnapshot {
        var draft = BusinessCardDraft.fixture; draft.name = name; draft.ocrRawText = "Automatic OCR"
        return CardRecognitionSnapshot(recognizedAt: Date(timeIntervalSince1970: 100), rawText: "Automatic OCR", fields: draft, processing: metadata)
    }

    private func assets(_ color: UIColor) -> CardImageAssets {
        CardImageAssets(originalData: image(color), processedData: image(color), processing: metadata,
                        initialRecognition: snapshot("Automatic"), latestRecognition: snapshot("Automatic"))
    }

    private func image(_ color: UIColor) -> Data {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 240, height: 120), format: format).pngData {
            color.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 240, height: 120))
        }
    }

    private func directory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func files(_ directory: URL) throws -> Set<String> {
        let imageDirectory = directory.appendingPathComponent("CardImages")
        guard FileManager.default.fileExists(atPath: imageDirectory.path) else { return [] }
        return Set(try FileManager.default.contentsOfDirectory(atPath: imageDirectory.path))
    }

    private func memoryContainer() throws -> ModelContainer {
        try ModelContainer(for: BusinessCard.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    nonisolated private static func recognition(_ data: Data, name: String) -> BusinessCardRecognitionResult {
        var draft = BusinessCardDraft.fixture; draft.name = name; draft.ocrRawText = "New OCR"
        return BusinessCardRecognitionResult(imageData: data, rawText: "New OCR", draft: draft,
                                              didApplyPerspectiveCorrection: true, selectedSource: .manualCrop,
                                              originalRawText: "", correctedRawText: "New OCR", issues: [], didFailRecognition: false)
    }
}

private final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    func increment() { lock.lock(); value += 1; lock.unlock() }
}
