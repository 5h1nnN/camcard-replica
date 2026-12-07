import Foundation
import SwiftData

// Frozen storage shape from 643b7ad, before phoneItems/emailItems existed.
// Creating a file store with these entities exercises the real lightweight upgrade.
enum LegacyContactSchema {
    @Model
    final class BusinessCard {
        @Attribute(.unique) var id: UUID
        var originalImagePath: String?
        var ocrRawText: String
        var name: String
        var company: String
        var jobTitle: String
        var mobilePhone: String
        var officePhone: String
        var faxPhone: String = ""
        var email: String
        var website: String
        var address: String
        var notes: String
        var isFavorite: Bool
        var groupIDs: [UUID] = []
        var systemContactIdentifier: String?
        var createdAt: Date
        var updatedAt: Date

        init(id: UUID, groupID: UUID) {
            self.id = id
            originalImagePath = "CardImages/legacy.png"
            ocrRawText = "LEGACY RAW TEXT"
            name = "Legacy Example"
            company = "Example Systems"
            jobTitle = "Engineer"
            mobilePhone = "+86 138 0000 0030"
            officePhone = "021-5555-4400"
            faxPhone = "021-5556-4400"
            email = "legacy@example.com"
            website = "https://example.com"
            address = "88 Example Road"
            notes = "Keep this note"
            isFavorite = true
            groupIDs = [groupID]
            systemContactIdentifier = "legacy-contact-binding"
            createdAt = Date(timeIntervalSince1970: 1_700_000_000)
            updatedAt = Date(timeIntervalSince1970: 1_700_001_234)
        }
    }

    @Model
    final class CardGroup {
        @Attribute(.unique) var id: UUID
        var name: String
        var createdAt: Date
        var updatedAt: Date
        var sortOrder: Int

        init(id: UUID) {
            self.id = id
            name = "Legacy Group"
            createdAt = Date(timeIntervalSince1970: 1_700_000_000)
            updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
            sortOrder = 3
        }
    }
}
