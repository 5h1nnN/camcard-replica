//
//  TagFieldExtractor.swift
//  CamCardRepl
//

import Foundation

/// Deterministic, offline extractor. A value is taken from a line whose text
/// starts with a recognized field tag, using the text after the tag as the
/// value. Because cards print the person's name without a label, the first
/// line that is not a tag, a logo stamp, or a labelled line is used as the
/// name. No other value is inferred, guessed, or completed. Runs identically
/// on every call and makes no network request.
nonisolated struct TagFieldExtractor: FieldExtracting {

    /// The confidence recorded for a tag match. Tag parsing has no probabilistic
    /// input, so every accepted value carries the same full score.
    static let confidence: Double = 1

    private static let tags: [(alias: String, field: ExtractionField)] = {
        let entries: [(String, ExtractionField)] = [
            ("full name", .name),
            ("name", .name),
            ("姓名", .name),
            ("名字", .name),

            ("company name", .company),
            ("company", .company),
            ("organization", .company),
            ("organisation", .company),
            ("公司名称", .company),
            ("公司", .company),
            ("单位", .company),

            ("job title", .jobTitle),
            ("position", .jobTitle),
            ("title", .jobTitle),
            ("role", .jobTitle),
            ("职务", .jobTitle),
            ("职位", .jobTitle),
            ("头衔", .jobTitle),

            ("mobile phone", .mobilePhone),
            ("mobile", .mobilePhone),
            ("cell phone", .mobilePhone),
            ("cell", .mobilePhone),
            ("手机号码", .mobilePhone),
            ("手机", .mobilePhone),

            ("work tel", .workPhone),
            ("work phone", .workPhone),
            ("telephone", .workPhone),
            ("office phone", .workPhone),
            ("office", .workPhone),
            ("phone", .workPhone),
            ("tel", .workPhone),
            ("work", .workPhone),
            ("办公电话", .workPhone),
            ("座机", .workPhone),
            ("电话", .workPhone),

            ("fax", .fax),
            ("传真", .fax),

            ("e-mail", .email),
            ("email", .email),
            ("mail", .email),
            ("电子邮箱", .email),
            ("电子邮件", .email),
            ("邮箱", .email),

            ("home page", .website),
            ("homepage", .website),
            ("website", .website),
            ("web", .website),
            ("url", .website),
            ("网址", .website),
            ("网站", .website),
            ("主页", .website),

            ("company address", .address),
            ("address", .address),
            ("addr", .address),
            ("公司地址", .address),
            ("地址", .address)
        ]
        // Longer aliases are tried first so "company address" wins over "company"
        // and "mobile phone" over "mobile".
        return entries
            .map { (alias: $0.0, field: $0.1) }
            .sorted { $0.alias.count > $1.alias.count }
    }()

    nonisolated func extract(rawText: String, lines: [OCRLineObservation]) async -> ExtractionResult {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !lines.isEmpty else {
            return .empty
        }

        var fields: [ExtractionField: ExtractedField] = [:]
        var taggedIndices: Set<Int> = []
        for (index, line) in lines.enumerated() {
            guard let parsed = Self.parse(line.text) else {
                continue
            }
            taggedIndices.insert(index)
            guard fields[parsed.field] == nil else {
                continue
            }
            fields[parsed.field] = ExtractedField(
                value: parsed.value,
                confidence: Self.confidence,
                sourceLines: [index]
            )
        }

        if fields[.name] == nil,
           let index = Self.firstNameIndex(in: lines, excluding: taggedIndices) {
            fields[.name] = ExtractedField(
                value: lines[index].text.trimmingCharacters(in: .whitespacesAndNewlines),
                confidence: Self.confidence,
                sourceLines: [index]
            )
        }

        return GroundingValidator.validate(ExtractionResult(fields: fields), lines: lines)
    }

    // MARK: - Name without a tag

    /// The first line a person's name can occupy: it must not be a tag line,
    /// a logo stamp, or a labelled line such as "Mailing address: …".
    static func firstNameIndex(in lines: [OCRLineObservation], excluding tagged: Set<Int>) -> Int? {
        for (index, line) in lines.enumerated() {
            guard !tagged.contains(index) else { continue }
            let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, !isLogoStamp(text), !looksLikeTag(text) else { continue }
            guard !text.contains(":"), !text.contains("：") else { continue }
            return index
        }
        return nil
    }

    /// A logo stamp is the short mark printed above the name: two or three ASCII
    /// letters or digits, or a single character such as a Chinese company glyph.
    static func isLogoStamp(_ text: String) -> Bool {
        if text.count == 1 {
            return true
        }
        guard text.count <= 3 else { return false }
        return text.unicodeScalars.allSatisfy { $0.isASCII && CharacterSet.alphanumerics.contains($0) }
    }

    /// True when the line begins with any known tag, including a tag whose value
    /// is empty, so a label line is never mistaken for a name.
    static func looksLikeTag(_ text: String) -> Bool {
        tags.contains { remainder(after: $0.alias, in: text) != nil }
    }

    // MARK: - Tag parsing

    /// Matches one tag at the start of the line and returns the field plus the
    /// text after the tag. A tag must be followed by `:`, `：`, or whitespace.
    static func parse(_ text: String) -> (field: ExtractionField, value: String)? {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return nil }

        for entry in tags {
            guard let remainder = remainder(after: entry.alias, in: line) else {
                continue
            }
            let value = trimmedValue(remainder)
            guard !value.isEmpty else { return nil }
            return (entry.field, value)
        }
        return nil
    }

    /// Returns the text after a leading alias, or nil when the line does not
    /// begin with that tag followed by a separator.
    private static func remainder(after alias: String, in line: String) -> String? {
        guard line.count >= alias.count else { return nil }
        let prefix = String(line.prefix(alias.count))
        guard prefix.compare(alias, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame else {
            return nil
        }

        var remainder = String(line.dropFirst(alias.count))
        guard let first = remainder.first else { return nil }
        guard first == ":" || first == "：" || first.isWhitespace else { return nil }

        while let first = remainder.first, first.isWhitespace {
            remainder.removeFirst()
        }
        if let first = remainder.first, first == ":" || first == "：" {
            remainder.removeFirst()
        } else if remainder.contains(":") || remainder.contains("：") {
            // A whitespace-separated tag followed by another label, as in
            // "Telephone number: …", is a different tag and not this field.
            return nil
        }
        return remainder
    }

    /// Trims whitespace and a leading separator left over from the tag.
    private static func trimmedValue(_ text: String) -> String {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while let first = value.first, first == ":" || first == "：" || first == "-" || first == "|" {
            value.removeFirst()
            value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return value
    }
}
