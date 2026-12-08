import Foundation

nonisolated enum CardRecognitionImageSource: String, Codable, Equatable, Sendable {
    case original
    case corrected
    case manualCrop
}

struct CardRecognitionIssue: Codable, Equatable, Sendable {
    enum Stage: String, Codable, Sendable {
        case perspectiveCorrection
        case originalOCR
        case correctedOCR
    }

    let stage: Stage
    let domain: String
    let code: Int

    nonisolated init(stage: Stage, error: any Error) {
        let error = error as NSError
        self.stage = stage
        domain = error.domain
        code = error.code
    }
}

struct BusinessCardRecognitionResult: Sendable {
    let imageData: Data
    let rawText: String
    let draft: BusinessCardDraft
    let didApplyPerspectiveCorrection: Bool
    let selectedSource: CardRecognitionImageSource
    let originalRawText: String
    let correctedRawText: String
    let issues: [CardRecognitionIssue]
    let didFailRecognition: Bool
}

enum BusinessCardRecognitionPipeline {
    nonisolated static func recognizeConfirmed(
        _ imageData: Data,
        recognize: @Sendable (Data) async throws -> String = VisionTextRecognizer.recognizeText
    ) async -> BusinessCardRecognitionResult {
        let attempt = await recognizeImage(imageData, stage: .correctedOCR, recognize: recognize)
        return result(imageData: imageData, rawText: attempt.rawText, didApplyPerspectiveCorrection: true,
                      selectedSource: .manualCrop, originalRawText: "", correctedRawText: attempt.rawText,
                      issues: [attempt.issue].compactMap { $0 }, didFailRecognition: attempt.issue != nil)
    }
    nonisolated static func process(
        _ imageData: Data,
        correct: @Sendable (Data) async throws -> CardImageCorrectionResult = CardPerspectiveCorrector.correct,
        recognize: @Sendable (Data) async throws -> String = VisionTextRecognizer.recognizeText
    ) async -> BusinessCardRecognitionResult {
        var issues: [CardRecognitionIssue] = []
        let correction: CardImageCorrectionResult?
        do {
            correction = try await correct(imageData)
        } catch {
            issues.append(CardRecognitionIssue(stage: .perspectiveCorrection, error: error))
            correction = nil
        }
        guard let correction, correction.didCorrectPerspective else {
            let attempt = await recognizeImage(imageData, stage: .originalOCR, recognize: recognize)
            return result(
                imageData: imageData,
                rawText: attempt.rawText,
                didApplyPerspectiveCorrection: false,
                selectedSource: .original,
                originalRawText: attempt.rawText,
                correctedRawText: "",
                issues: issues + [attempt.issue].compactMap { $0 },
                didFailRecognition: attempt.issue != nil
            )
        }

        async let originalTask = recognizeImage(imageData, stage: .originalOCR, recognize: recognize)
        async let correctedTask = recognizeImage(correction.imageData, stage: .correctedOCR, recognize: recognize)
        let (original, corrected) = await (originalTask, correctedTask)
        let originalText = original.rawText
        let correctedText = corrected.rawText

        let correctedScore = recognitionQualityScore(correctedText)
        let originalScore = recognitionQualityScore(originalText)
        let useCorrected = !correctedText.isEmpty && correctedScore >= originalScore
        let selectedText = useCorrected ? correctedText : originalText

        return result(
            imageData: useCorrected ? correction.imageData : imageData,
            rawText: selectedText,
            didApplyPerspectiveCorrection: useCorrected,
            selectedSource: useCorrected ? .corrected : .original,
            originalRawText: originalText,
            correctedRawText: correctedText,
            issues: issues + [original.issue, corrected.issue].compactMap { $0 },
            didFailRecognition: original.issue != nil && corrected.issue != nil
        )
    }

    nonisolated static func recognitionQualityScore(_ rawText: String) -> Int {
        let lines = BusinessCardFieldParser.normalizedLines(in: rawText)
        guard !lines.isEmpty else { return 0 }
        let draft = BusinessCardFieldParser.parse(rawText)
        let structuredValues = [
            draft.name, draft.company, draft.jobTitle,
            draft.mobilePhone, draft.officePhone, draft.faxPhone,
            draft.email, draft.website, draft.address
        ].filter { !$0.isEmpty }.count
        let contactValues = [
            draft.mobilePhone, draft.officePhone, draft.faxPhone,
            draft.email, draft.website
        ].filter { !$0.isEmpty }.count
        let characterCount = min(lines.joined().count, 500)
        return structuredValues * 100 + contactValues * 80 + lines.count * 20 + characterCount
    }

    private struct TextAttempt: Sendable {
        let rawText: String
        let issue: CardRecognitionIssue?
    }

    nonisolated private static func recognizeImage(
        _ imageData: Data,
        stage: CardRecognitionIssue.Stage,
        recognize: @Sendable (Data) async throws -> String
    ) async -> TextAttempt {
        do {
            return TextAttempt(rawText: try await recognize(imageData), issue: nil)
        } catch {
            return TextAttempt(rawText: "", issue: CardRecognitionIssue(stage: stage, error: error))
        }
    }

    nonisolated private static func result(
        imageData: Data,
        rawText: String,
        didApplyPerspectiveCorrection: Bool,
        selectedSource: CardRecognitionImageSource,
        originalRawText: String,
        correctedRawText: String,
        issues: [CardRecognitionIssue],
        didFailRecognition: Bool
    ) -> BusinessCardRecognitionResult {
        BusinessCardRecognitionResult(
            imageData: imageData,
            rawText: rawText,
            draft: BusinessCardFieldParser.parse(rawText),
            didApplyPerspectiveCorrection: didApplyPerspectiveCorrection,
            selectedSource: selectedSource,
            originalRawText: originalRawText,
            correctedRawText: correctedRawText,
            issues: issues,
            didFailRecognition: didFailRecognition
        )
    }
}
