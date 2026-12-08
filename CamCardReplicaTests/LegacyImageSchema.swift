import Foundation
import SwiftData
@testable import CamCardReplica

// R1 storage shape (dd887a5): multi-value contacts, one image, no R2 image metadata.
enum LegacyImageSchema {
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
        var phoneItems: [CardPhone]? = nil
        var emailItems: [CardEmail]? = nil
        var website: String
        var address: String
        var notes: String
        var isFavorite: Bool
        var groupIDs: [UUID] = []
        var systemContactIdentifier: String?
        var createdAt: Date
        var updatedAt: Date

        init(id: UUID, path: String, draft: BusinessCardDraft) {
            self.id = id
            originalImagePath = path
            ocrRawText = draft.ocrRawText
            name = draft.name
            company = draft.company
            jobTitle = draft.jobTitle
            mobilePhone = draft.mobilePhone
            officePhone = draft.officePhone
            faxPhone = draft.faxPhone
            email = draft.email
            phoneItems = draft.phones
            emailItems = draft.emails
            website = draft.website
            address = draft.address
            notes = draft.notes
            isFavorite = true
            systemContactIdentifier = "r1-contact-binding"
            createdAt = Date(timeIntervalSince1970: 100)
            updatedAt = Date(timeIntervalSince1970: 200)
        }
    }
}
