import Foundation
import CoreGraphics
import Observation

@MainActor
@Observable
final class CardCropEditorModel {
    let input: CardCropInput
    private(set) var displayData: Data?
    private(set) var quarterTurns: Int
    private(set) var quadrilateral = CardCropGeometry.fullImage
    private(set) var usesWholeImage = false
    private var suggested = CardCropGeometry.fullImage

    init(input: CardCropInput) {
        self.input = input
        quarterTurns = input.processing?.quarterTurns ?? 0
    }

    func prepare(resetSelection: Bool = false) async throws {
        let data = input.sourceData, turns = quarterTurns
        let prepared = try await Task.detached(priority: .userInitiated) {
            let display = try CardPerspectiveCorrector.preparedImage(data, quarterTurns: turns)
            let quad = try? CardPerspectiveCorrector.suggestedQuadrilateral(display)
            return (display, quad)
        }.value
        try Task.checkCancellation()
        displayData = prepared.0
        suggested = prepared.1.flatMap { CardCropGeometry.isValid($0) ? $0 : nil } ?? CardCropGeometry.fullImage
        if !resetSelection, let processing = input.processing {
            quadrilateral = processing.quadrilateral.flatMap { CardCropGeometry.isValid($0) ? $0 : nil } ?? CardCropGeometry.fullImage
            usesWholeImage = processing.quadrilateral == nil
        } else {
            quadrilateral = suggested
            usesWholeImage = false
        }
    }

    func moveCorner(_ index: Int, to point: CGPoint) {
        let candidate = CardCropGeometry.replacing(index, with: point, in: quadrilateral)
        guard CardCropGeometry.isValid(candidate) else { return }
        quadrilateral = candidate
        usesWholeImage = false
    }

    func reset() { quadrilateral = suggested; usesWholeImage = false }
    func keepWholeImage() { quadrilateral = CardCropGeometry.fullImage; usesWholeImage = true }

    func rotate() async throws {
        let previous = quarterTurns
        quarterTurns = (quarterTurns + 1) % 4
        do { try await prepare(resetSelection: true) }
        catch { quarterTurns = previous; throw error }
    }

    func selection() async throws -> CardCropSelection {
        guard let displayData else { throw CardPerspectiveCorrectionError.unreadableImage }
        let whole = usesWholeImage, turns = quarterTurns, quad = quadrilateral, input = input
        let processed = try await Task.detached(priority: .userInitiated) {
            if whole { return turns == 0 ? input.sourceData : displayData }
            return try CardPerspectiveCorrector.correctedImage(in: displayData, quadrilateral: quad).imageData
        }.value
        try Task.checkCancellation()
        let metadata = CardImageProcessing(quarterTurns: turns, quadrilateral: whole ? nil : quad,
                                           source: whole && turns == 0 ? .original : .manualCrop)
        return CardCropSelection(input: input, processedData: processed, processing: metadata)
    }
}
