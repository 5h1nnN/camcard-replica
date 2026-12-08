import Foundation
import Observation
import PhotosUI
import SwiftUI
import UIKit

enum CardImportState: Equatable {
    case idle
    case loadingImage
    case detectingEdges
    case recognizing
    case ready
    case noText
    case failed(message: String)
}

enum CardImportOutcome: Equatable {
    case cancelled
    case ready
    case noText
    case failed(message: String)
}

@MainActor
@Observable
final class CardImportSession {
    private let recognizeImage: @Sendable (Data) async -> BusinessCardRecognitionResult
    private let recognizeConfirmedImage: @Sendable (Data) async -> BusinessCardRecognitionResult
    var draft: BusinessCardDraft
    private(set) var originalImageData: Data?
    private(set) var processedImageData: Data?
    private(set) var legacyImageData: Data?
    private(set) var processing: CardImageProcessing?
    private(set) var initialRecognition: CardRecognitionSnapshot?
    private(set) var latestRecognition: CardRecognitionSnapshot?
    private(set) var hasPendingImages = false
    private(set) var state: CardImportState = .idle
    private(set) var isManualEntry = false
    private(set) var editingCardID: UUID?
    private(set) var savedCardID: UUID?
    private(set) var didApplyPerspectiveCorrection = false

    init(
        draft: BusinessCardDraft = .fixture,
        imageData: Data? = nil,
        recognizeImage: @escaping @Sendable (Data) async -> BusinessCardRecognitionResult = {
            await BusinessCardRecognitionPipeline.process($0)
        },
        recognizeConfirmedImage: @escaping @Sendable (Data) async -> BusinessCardRecognitionResult = {
            await BusinessCardRecognitionPipeline.recognizeConfirmed($0)
        }
    ) {
        self.draft = draft
        self.originalImageData = imageData
        self.processedImageData = imageData
        self.recognizeImage = recognizeImage
        self.recognizeConfirmedImage = recognizeConfirmedImage
    }

    var imageData: Data? { processedImageData ?? originalImageData ?? legacyImageData }

    var pendingAssets: CardImageAssets? {
        guard hasPendingImages else { return nil }
        return CardImageAssets(originalData: originalImageData, processedData: processedImageData,
                               processing: processing, initialRecognition: initialRecognition, latestRecognition: latestRecognition, legacyData: legacyImageData)
    }

    var cropInput: CardCropInput? {
        guard let data = originalImageData ?? legacyImageData ?? processedImageData else { return nil }
        return CardCropInput(sourceData: data, isVerifiedOriginal: originalImageData != nil, processing: processing)
    }

    var selectedImage: UIImage? {
        imageData.flatMap(UIImage.init(data:))
    }

    func beginNewImport() {
        state = .idle
        isManualEntry = false
        editingCardID = nil
        savedCardID = nil
        didApplyPerspectiveCorrection = false
        initialRecognition = nil
        latestRecognition = nil
        processing = nil
        hasPendingImages = false
    }

    func importPhoto(_ item: PhotosPickerItem?) async -> CardImportOutcome {
        guard let item else { return .cancelled }
        let previousDraft = draft
        let previousImageData = imageData
        state = .loadingImage
        isManualEntry = false
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  UIImage(data: data) != nil else {
                return fail(
                    "无法读取所选图片，请重新选择 JPEG、PNG 或 HEIC 图片。",
                    restoring: previousDraft,
                    imageData: previousImageData
                )
            }

            return await processImageData(data)
        } catch {
            return fail(
                error.localizedDescription,
                restoring: previousDraft,
                imageData: previousImageData
            )
        }
    }

    func stagePhoto(_ item: PhotosPickerItem) async throws -> CardCropInput {
        state = .loadingImage
        defer { state = .idle }
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw CardPerspectiveCorrectionError.unreadableImage
        }
        return try stageImageData(data)
    }

    func stageImageData(_ data: Data) throws -> CardCropInput {
        guard UIImage(data: data) != nil else { throw CardPerspectiveCorrectionError.unreadableImage }
        return CardCropInput(sourceData: data, isVerifiedOriginal: true)
    }

    func importImageData(_ data: Data) async -> CardImportOutcome {
        let previousDraft = draft
        let previousImageData = imageData
        guard UIImage(data: data) != nil else {
            return fail(
                "无法读取拍摄的图片，请重新拍摄。",
                restoring: previousDraft,
                imageData: previousImageData
            )
        }
        return await processImageData(data)
    }

    func continueWithManualEntry() {
        draft = .empty
        state = .ready
        isManualEntry = true
        didApplyPerspectiveCorrection = false
    }

    func loadFixture() {
        draft = .fixture
        originalImageData = UIImage(named: FixtureCatalog.syntheticBusinessCard.assetName)?.pngData()
        processedImageData = originalImageData
        legacyImageData = nil
        processing = CardImageProcessing(quarterTurns: 0, quadrilateral: nil, source: .original)
        let snapshot = CardRecognitionSnapshot(recognizedAt: .now, rawText: draft.ocrRawText, fields: draft, processing: processing!)
        initialRecognition = snapshot
        latestRecognition = snapshot
        hasPendingImages = true
        state = .ready
        isManualEntry = false
        editingCardID = nil
        savedCardID = nil
        didApplyPerspectiveCorrection = false
    }

    func prepareForEditing(_ card: BusinessCard, imageData: Data?, processedImageData: Data? = nil, legacyImageData: Data? = nil) {
        draft = card.draft
        self.originalImageData = card.hasVerifiedOriginal ? imageData : nil
        self.legacyImageData = legacyImageData ?? (card.hasVerifiedOriginal ? nil : imageData)
        self.processedImageData = processedImageData ?? imageData ?? legacyImageData
        processing = card.hasVerifiedOriginal && imageData == nil ? nil : card.imageProcessing
        initialRecognition = card.initialRecognition
        latestRecognition = card.latestRecognition
        hasPendingImages = false
        state = .ready
        isManualEntry = false
        editingCardID = card.id
        savedCardID = nil
        didApplyPerspectiveCorrection = card.imageProcessing?.quadrilateral != nil
    }

    func markSaved(cardID: UUID) {
        editingCardID = cardID
        savedCardID = cardID
        state = .ready
        hasPendingImages = false
    }

    func proposal(for selection: CardCropSelection) async throws -> CardCropProposal {
        let result = await recognizeConfirmedImage(selection.processedData)
        guard !result.didFailRecognition else { throw CardCropError.recognitionFailed }
        let snapshot = CardRecognitionSnapshot(recognizedAt: .now, rawText: result.rawText, fields: result.draft, processing: selection.processing)
        return CardCropProposal(selection: selection, recognition: result, snapshot: snapshot)
    }

    @discardableResult
    func accept(_ proposal: CardCropProposal, replacingFields: Bool, startingNewImport: Bool = false) -> CardImportOutcome {
        if startingNewImport { beginNewImport() }
        let selection = proposal.selection
        if selection.input.isVerifiedOriginal {
            originalImageData = selection.input.sourceData
            if editingCardID == nil { legacyImageData = nil }
        } else {
            originalImageData = nil
            legacyImageData = selection.input.sourceData
        }
        processedImageData = selection.processedData
        processing = selection.processing
        latestRecognition = proposal.snapshot
        if editingCardID == nil && initialRecognition == nil { initialRecognition = proposal.snapshot }
        if replacingFields {
            let notes = draft.notes
            draft = proposal.recognition.draft
            draft.notes = startingNewImport ? "" : notes
        }
        didApplyPerspectiveCorrection = selection.processing.quadrilateral != nil
        hasPendingImages = true
        let noText = BusinessCardFieldParser.normalizedLines(in: proposal.recognition.rawText).isEmpty
        state = noText && replacingFields ? .noText : .ready
        isManualEntry = false
        return state == .noText ? .noText : .ready
    }

    private func processImageData(_ data: Data) async -> CardImportOutcome {
        state = .detectingEdges
        isManualEntry = false
        state = .recognizing
        let recognition = await recognizeImage(data)
        guard !recognition.didFailRecognition else {
            return fail(
                "文字识别失败，请重新选择图片或稍后重试。",
                restoring: draft,
                imageData: imageData
            )
        }
        originalImageData = data
        processedImageData = recognition.imageData
        legacyImageData = nil
        processing = CardImageProcessing(quarterTurns: 0, quadrilateral: nil, source: recognition.selectedSource)
        let snapshot = CardRecognitionSnapshot(recognizedAt: .now, rawText: recognition.rawText, fields: recognition.draft, processing: processing!)
        initialRecognition = snapshot
        latestRecognition = snapshot
        hasPendingImages = true
        didApplyPerspectiveCorrection = recognition.didApplyPerspectiveCorrection
        guard !BusinessCardFieldParser.normalizedLines(in: recognition.rawText).isEmpty else {
            draft = .empty
            state = .noText
            return .noText
        }

        draft = recognition.draft
        state = .ready
        return .ready
    }

    private func fail(
        _ message: String,
        restoring previousDraft: BusinessCardDraft,
        imageData previousImageData: Data?
    ) -> CardImportOutcome {
        // New image references are published only after successful recognition.
        didApplyPerspectiveCorrection = false
        draft = previousDraft
        let safeMessage = message.isEmpty ? "识别失败，请重新选择图片。" : message
        state = .failed(message: safeMessage)
        return .failed(message: safeMessage)
    }
}
