import Foundation
import ImageIO

nonisolated struct CardDetailImageReference: Equatable, Identifiable, Sendable {
    enum Role: String, Sendable { case original, processed, retained, additionalRetained }
    let role: Role
    let path: String
    var id: String { role.rawValue }
    var title: String {
        switch role {
        case .original: "原始图片"
        case .processed: "处理图片"
        case .retained: "留存图片"
        case .additionalRetained: "补充留存图片"
        }
    }

    @MainActor static func references(for card: BusinessCard) -> [Self] {
        var result: [Self] = []
        if let path = card.originalImagePath {
            result.append(Self(role: card.hasVerifiedOriginal ? .original : .retained, path: path))
        }
        if let path = card.processedImagePath { result.append(Self(role: .processed, path: path)) }
        if let path = card.legacyImagePath, !result.contains(where: { $0.path == path }) {
            result.append(Self(role: result.contains(where: { $0.role == .retained }) ? .additionalRetained : .retained, path: path))
        }
        return result
    }
}

nonisolated struct CardDetailImage: Identifiable, Sendable {
    let reference: CardDetailImageReference
    let data: Data?
    var id: String { reference.id }
}

enum CardDetailImages {
    nonisolated static func load(_ references: [CardDetailImageReference], store: CardImageStore = .live) async -> [CardDetailImage] {
        await Task.detached(priority: .userInitiated) {
            references.map { reference in
                let bytes = try? store.load(relativePath: reference.path)
                let readable = bytes.flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
                    .flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } != nil
                return CardDetailImage(reference: reference, data: readable ? bytes : nil)
            }
        }.value
    }
}
