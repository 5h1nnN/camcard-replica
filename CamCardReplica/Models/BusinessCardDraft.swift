import Foundation

nonisolated struct BusinessCardDraft: Codable, Equatable, Sendable {
    var ocrRawText: String
    var name: String
    var company: String
    var jobTitle: String
    var phones: [CardPhone]
    var emails: [CardEmail]
    var website: String
    var address: String
    var notes: String

    nonisolated init(
        ocrRawText: String, name: String, company: String, jobTitle: String,
        mobilePhone: String, officePhone: String, faxPhone: String, email: String,
        website: String, address: String, notes: String,
        phones: [CardPhone]? = nil, emails: [CardEmail]? = nil
    ) {
        self.ocrRawText = ocrRawText
        self.name = name
        self.company = company
        self.jobTitle = jobTitle
        self.website = website
        self.address = address
        self.notes = notes
        self.phones = phones ?? [
            CardPhone(id: CardContactNormalization.legacyID(1), kind: .mobile, value: mobilePhone),
            CardPhone(id: CardContactNormalization.legacyID(2), kind: .office, value: officePhone),
            CardPhone(id: CardContactNormalization.legacyID(3), kind: .fax, value: faxPhone)
        ]
        self.emails = emails ?? [CardEmail(id: CardContactNormalization.legacyID(4), value: email)]
    }

    nonisolated var mobilePhone: String {
        get { primaryPhone(.mobile) }
        set { setPrimaryPhone(.mobile, value: newValue) }
    }

    nonisolated var officePhone: String {
        get { primaryPhone(.office) }
        set { setPrimaryPhone(.office, value: newValue) }
    }

    nonisolated var faxPhone: String {
        get { primaryPhone(.fax) }
        set { setPrimaryPhone(.fax, value: newValue) }
    }

    nonisolated var email: String {
        get { emails.first(where: { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?.value ?? "" }
        set {
            let index = emails.firstIndex { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                ?? emails.indices.first
            if let index { emails[index].value = newValue }
            else { emails.append(CardEmail(value: newValue)) }
        }
    }

    nonisolated mutating func prepareContactRows() {
        for kind in [CardPhoneKind.mobile, .office, .fax] where !phones.contains(where: { $0.kind == kind }) {
            phones.append(CardPhone(kind: kind))
        }
        if emails.isEmpty { emails.append(CardEmail()) }
    }

    nonisolated private func primaryPhone(_ kind: CardPhoneKind) -> String {
        phones.first { $0.kind == kind && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }?.value ?? ""
    }

    nonisolated private mutating func setPrimaryPhone(_ kind: CardPhoneKind, value: String) {
        let index = phones.firstIndex { $0.kind == kind && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            ?? phones.firstIndex { $0.kind == kind }
        if let index { phones[index].value = value }
        else { phones.append(CardPhone(kind: kind, value: value)) }
    }

    nonisolated static let empty = BusinessCardDraft(
        ocrRawText: "",
        name: "",
        company: "",
        jobTitle: "",
        mobilePhone: "",
        officePhone: "",
        faxPhone: "",
        email: "",
        website: "",
        address: "",
        notes: ""
    )

    nonisolated static var fixture: BusinessCardDraft {
        let fixture = FixtureCatalog.syntheticBusinessCard
        return BusinessCardDraft(
            ocrRawText: fixture.rawText,
            name: fixture.name,
            company: fixture.company,
            jobTitle: fixture.jobTitle,
            mobilePhone: fixture.mobilePhone,
            officePhone: fixture.officePhone,
            faxPhone: fixture.faxPhone,
            email: fixture.email,
            website: fixture.website,
            address: fixture.address,
            notes: ""
        )
    }
}
