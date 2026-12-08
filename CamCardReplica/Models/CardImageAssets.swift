import Foundation

enum CardCropError: LocalizedError {
    case recognitionFailed
    var errorDescription: String? { "文字识别失败，请重试或重新选择图片。" }
}

nonisolated struct CardImageProcessing: Codable, Equatable, Sendable {
    var quarterTurns: Int
    var quadrilateral: CardQuadrilateral?
    var source: CardRecognitionImageSource
}

nonisolated struct CardRecognitionSnapshot: Codable, Equatable, Sendable {
    let recognizedAt: Date
    let rawText: String
    let fields: BusinessCardDraft
    let processing: CardImageProcessing
}

struct CardImageAssets: Equatable, Sendable {
    let originalData: Data?
    let processedData: Data?
    let processing: CardImageProcessing?
    let initialRecognition: CardRecognitionSnapshot?
    let latestRecognition: CardRecognitionSnapshot?
    var legacyData: Data? = nil
}

struct CardCropInput: Identifiable, Sendable {
    let id = UUID()
    let sourceData: Data
    let isVerifiedOriginal: Bool
    var processing: CardImageProcessing? = nil
}

struct CardCropSelection: Sendable {
    let input: CardCropInput
    let processedData: Data
    let processing: CardImageProcessing
}

struct CardCropProposal: Sendable {
    let selection: CardCropSelection
    let recognition: BusinessCardRecognitionResult
    let snapshot: CardRecognitionSnapshot
}
