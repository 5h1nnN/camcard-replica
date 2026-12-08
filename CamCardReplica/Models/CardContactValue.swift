import Foundation

nonisolated enum CardPhoneKind: String, Codable, CaseIterable, Sendable {
    case mobile, office, fax, other

    nonisolated var title: String {
        switch self {
        case .mobile: "手机"
        case .office: "座机"
        case .fax: "传真"
        case .other: "其他电话"
        }
    }
}

nonisolated enum CardEmailKind: String, Codable, CaseIterable, Sendable {
    case work, personal, other

    nonisolated var title: String {
        switch self {
        case .work: "工作邮箱"
        case .personal: "个人邮箱"
        case .other: "其他邮箱"
        }
    }
}

nonisolated struct CardPhone: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var kind: CardPhoneKind
    var value: String

    nonisolated init(id: UUID = UUID(), kind: CardPhoneKind = .mobile, value: String = "") {
        self.id = id
        self.kind = kind
        self.value = value
    }
}

nonisolated struct CardEmail: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var kind: CardEmailKind
    var value: String

    nonisolated init(id: UUID = UUID(), kind: CardEmailKind = .work, value: String = "") {
        self.id = id
        self.kind = kind
        self.value = value
    }
}

enum CardContactNormalization {
    nonisolated static func digits(_ value: String) -> String {
        let folded = value.folding(options: [.widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        return String(folded.unicodeScalars.filter(CharacterSet.decimalDigits.contains))
    }

    nonisolated static func email(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    nonisolated static func phoneMatches(_ value: String, query: String) -> Bool {
        let allowed = CharacterSet.decimalDigits.union(CharacterSet(charactersIn: "+()- .\t\n"))
        guard query.unicodeScalars.allSatisfy(allowed.contains) else { return false }
        let needle = digits(query)
        guard needle.count >= 3 else { return false }
        let stored = digits(value)
        if stored.contains(needle) { return true }
        // Only remove the explicit Chinese country code for an 11-digit mobile.
        if needle.count == 13, needle.hasPrefix("86"), needle.dropFirst(2).hasPrefix("1") {
            return stored.contains(needle.dropFirst(2))
        }
        return false
    }

    nonisolated static func legacyID(_ index: UInt8) -> UUID {
        UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, index))
    }
}
