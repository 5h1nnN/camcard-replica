import SwiftData

@MainActor
enum CardContactMigration {
    @discardableResult
    static func materializeLegacyContacts(in context: ModelContext) throws -> Int {
        let cards = try context.fetch(FetchDescriptor<BusinessCard>())
        var changed = 0
        for card in cards where card.phoneItems == nil || card.emailItems == nil {
            let legacy = card.draft
            if card.phoneItems == nil { card.phoneItems = legacy.phones }
            if card.emailItems == nil { card.emailItems = legacy.emails }
            changed += 1
        }
        if changed > 0 {
            do { try context.save() }
            catch { context.rollback(); throw error }
        }
        return changed
    }
}
