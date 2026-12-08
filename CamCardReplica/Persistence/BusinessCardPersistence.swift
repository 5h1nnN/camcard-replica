import Foundation
import SwiftData

enum BusinessCardPersistenceError: LocalizedError {
    case recordNotFound

    var errorDescription: String? {
        switch self {
        case .recordNotFound:
            "这张名片已不存在，请返回名片夹刷新。"
        }
    }
}

@MainActor
enum BusinessCardPersistence {
    static func save(
        draft: BusinessCardDraft,
        imageData: Data?,
        editingCardID: UUID?,
        in context: ModelContext,
        imageStore: CardImageStore = .live,
        now: Date = .now,
        assets: CardImageAssets? = nil,
        commit: (ModelContext) throws -> Void = { try $0.save() }
    ) throws -> BusinessCard {
        let existing: BusinessCard?
        if let editingCardID {
            let descriptor = FetchDescriptor<BusinessCard>(
                predicate: #Predicate { $0.id == editingCardID }
            )
            guard let card = try context.fetch(descriptor).first else {
                throw BusinessCardPersistenceError.recordNotFound
            }

            existing = card
        } else {
            existing = nil
        }

        let card = existing ?? BusinessCard(draft: draft, createdAt: now, updatedAt: now)
        let previousDraft = card.draft
        let previousUpdatedAt = card.updatedAt
        let previousAssets = (
            original: card.originalImagePath, processed: card.processedImagePath, legacy: card.legacyImagePath,
            verified: card.hasVerifiedOriginal, processing: card.imageProcessingData,
            initial: card.initialRecognitionData, latest: card.latestRecognitionData
        )
        let encoder = JSONEncoder()
        let processingData = try assets?.processing.map { try encoder.encode($0) }
        let initialData = try assets?.initialRecognition.map { try encoder.encode($0) }
        let latestData = try assets?.latestRecognition.map { try encoder.encode($0) }
        let original = assets?.originalData ?? (existing == nil || card.originalImagePath == nil ? imageData : nil)
        let processed = assets?.processedData ?? (existing == nil ? imageData : nil)
        let previousPaths = Set([card.originalImagePath, card.processedImagePath, card.legacyImagePath].compactMap { $0 })
        var newPaths: [String] = []

        do {
            var originalPath = card.originalImagePath
            var processedPath = card.processedImagePath
            var legacyPath = card.legacyImagePath
            if let original {
                let savedData = card.hasVerifiedOriginal ? try imageStore.load(relativePath: originalPath) : nil
                if !card.hasVerifiedOriginal || savedData != original {
                    originalPath = try imageStore.save(original, for: card.id, role: .original)
                    if let originalPath { newPaths.append(originalPath) }
                }
            }
            if let processed, (try imageStore.load(relativePath: processedPath)) != processed {
                processedPath = try imageStore.save(processed, for: card.id, role: .processed)
                if let processedPath { newPaths.append(processedPath) }
            }
            if let legacy = assets?.legacyData {
                let previous = legacyPath ?? (card.hasVerifiedOriginal ? nil : card.originalImagePath)
                if try imageStore.load(relativePath: previous) == legacy {
                    legacyPath = previous
                } else {
                    legacyPath = try imageStore.save(legacy, for: card.id, role: .retained)
                    if let legacyPath { newPaths.append(legacyPath) }
                }
            }
            // Publish new references only after every file is safely written.
            if original != nil && !card.hasVerifiedOriginal && legacyPath == nil {
                legacyPath = card.originalImagePath
            }
            card.legacyImagePath = legacyPath
            card.originalImagePath = originalPath
            card.processedImagePath = processedPath
            if original != nil { card.hasVerifiedOriginal = true }
            if let processingData { card.imageProcessingData = processingData }
            if existing == nil { card.initialRecognitionData = initialData }
            if let latestData { card.latestRecognitionData = latestData }
            card.apply(draft, updatedAt: now)
            if existing == nil { context.insert(card) }
            try commit(context)

            let retained = Set([card.originalImagePath, card.processedImagePath, card.legacyImagePath].compactMap { $0 })
            for obsolete in previousPaths.subtracting(retained) { try? imageStore.delete(relativePath: obsolete) }
            return card
        } catch {
            context.rollback()
            if existing != nil {
                // SwiftData may keep observed values cached after rollback. Never
                // leave a live view referencing newly written files we now remove.
                card.apply(previousDraft, updatedAt: previousUpdatedAt)
                card.originalImagePath = previousAssets.original
                card.processedImagePath = previousAssets.processed
                card.legacyImagePath = previousAssets.legacy
                card.hasVerifiedOriginal = previousAssets.verified
                card.imageProcessingData = previousAssets.processing
                card.initialRecognitionData = previousAssets.initial
                card.latestRecognitionData = previousAssets.latest
            }
            for path in newPaths { try? imageStore.delete(relativePath: path) }
            throw error
        }
    }

    static func delete(
        _ card: BusinessCard,
        in context: ModelContext,
        imageStore: CardImageStore = .live
    ) throws {
        let imagePaths = Set([card.originalImagePath, card.processedImagePath, card.legacyImagePath].compactMap { $0 })
        context.delete(card)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        // The record is the source of truth. A file-system cleanup failure must not
        // resurrect a deleted card or leave the UI pointing at a removed model.
        for path in imagePaths { try? imageStore.delete(relativePath: path) }
    }
}
