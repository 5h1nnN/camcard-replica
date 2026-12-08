import Foundation
import SwiftData

@Model
final class BusinessCard {
    @Attribute(.unique) var id: UUID
    var originalImagePath: String?
    var processedImagePath: String? = nil
    var legacyImagePath: String? = nil
    var hasVerifiedOriginal: Bool = false
    var imageProcessingData: Data? = nil
    var initialRecognitionData: Data? = nil
    var latestRecognitionData: Data? = nil
    var ocrRawText: String
    var name: String
    var company: String
    var jobTitle: String
    var mobilePhone: String
    var officePhone: String
    var faxPhone: String = ""
    var email: String
    // Optional additive attributes allow old stores to open without losing their scalar values.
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

    init(
        id: UUID = UUID(),
        originalImagePath: String? = nil,
        draft: BusinessCardDraft,
        isFavorite: Bool = false,
        groupIDs: [UUID] = [],
        systemContactIdentifier: String? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.originalImagePath = originalImagePath
        self.ocrRawText = draft.ocrRawText
        self.name = draft.name
        self.company = draft.company
        self.jobTitle = draft.jobTitle
        self.mobilePhone = draft.mobilePhone
        self.officePhone = draft.officePhone
        self.faxPhone = draft.faxPhone
        self.email = draft.email
        self.phoneItems = draft.phones
        self.emailItems = draft.emails
        self.website = draft.website
        self.address = draft.address
        self.notes = draft.notes
        self.isFavorite = isFavorite
        self.groupIDs = groupIDs
        self.systemContactIdentifier = systemContactIdentifier
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var draft: BusinessCardDraft {
        BusinessCardDraft(
            ocrRawText: ocrRawText,
            name: name,
            company: company,
            jobTitle: jobTitle,
            mobilePhone: mobilePhone,
            officePhone: officePhone,
            faxPhone: faxPhone,
            email: email,
            website: website,
            address: address,
            notes: notes,
            phones: phoneItems,
            emails: emailItems
        )
    }

    var imageProcessing: CardImageProcessing? {
        imageProcessingData.flatMap { try? JSONDecoder().decode(CardImageProcessing.self, from: $0) }
    }

    var initialRecognition: CardRecognitionSnapshot? {
        initialRecognitionData.flatMap { try? JSONDecoder().decode(CardRecognitionSnapshot.self, from: $0) }
    }

    var latestRecognition: CardRecognitionSnapshot? {
        latestRecognitionData.flatMap { try? JSONDecoder().decode(CardRecognitionSnapshot.self, from: $0) }
    }

    func apply(_ draft: BusinessCardDraft, updatedAt: Date = .now) {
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
        self.updatedAt = updatedAt
    }

    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        let contacts = draft
        let values = [name, company, jobTitle, website, address]
            + contacts.phones.map(\.value) + contacts.emails.map(\.value)
        return values.contains { $0.localizedCaseInsensitiveContains(needle) }
            || contacts.phones.contains { CardContactNormalization.phoneMatches($0.value, query: needle) }
    }
}
