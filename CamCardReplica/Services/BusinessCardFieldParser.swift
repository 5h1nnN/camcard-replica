import Foundation

enum BusinessCardFieldParser {
    nonisolated static func parse(_ rawText: String) -> BusinessCardDraft {
        let lines = normalizedLines(in: rawText)
        guard !lines.isEmpty else { return .empty }

        let emails = emailValues(in: lines)
        let website = firstMatch(
            pattern: #"(?:https?://|www\.)[A-Z0-9][A-Z0-9._~:/?#\[\]@!$&'()*+,;=%-]*"#,
            in: rawText,
            options: [.caseInsensitive]
        ).trimmingCharacters(in: CharacterSet(charactersIn: ".,;，；"))

        let phones = phoneValues(in: lines)
        let excluded = Set(
            (emails.map(\.value) + [website] + phones.map(\.value))
                .filter { !$0.isEmpty }
                .flatMap { value in lines.filter { $0.localizedCaseInsensitiveContains(value) } }
        )
        let descriptiveLines = lines.filter { !excluded.contains($0) && !isContactOnlyLine($0) }

        let addressLine = descriptiveLines.first(where: isAddressLine) ?? ""
        let jobTitle = descriptiveLines.first(where: { $0 != addressLine && isJobTitleLine($0) }) ?? ""
        let recognizedCompany = descriptiveLines.first(where: {
            $0 != addressLine && $0 != jobTitle && isCompanyLine($0)
        }) ?? ""
        let nameLine = descriptiveLines.first(where: {
            $0 != recognizedCompany && $0 != jobTitle && $0 != addressLine && isPlausibleName($0)
        }) ?? ""
        let name = mergedBilingualName(
            startingWith: nameLine,
            in: descriptiveLines,
            excluding: [recognizedCompany, jobTitle, addressLine]
        )
        let company = recognizedCompany.isEmpty
            ? descriptiveLines.first(where: {
                !name.contains($0) && $0 != jobTitle && $0 != addressLine && isPlausibleCompanyFallback($0)
            }) ?? ""
            : recognizedCompany
        let address = stripKnownLabel(
            addressLine,
            labels: ["地址", "address", "street address", "office address"]
        )

        return BusinessCardDraft(
            ocrRawText: lines.joined(separator: "\n"),
            name: name,
            company: company,
            jobTitle: jobTitle,
            mobilePhone: "",
            officePhone: "",
            faxPhone: "",
            email: "",
            website: website,
            address: address,
            notes: "",
            phones: phones,
            emails: emails
        )
    }

    nonisolated static func normalizedLines(in rawText: String) -> [String] {
        var seen = Set<String>()
        return rawText
            .components(separatedBy: .newlines)
            .map { line in
                line.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    nonisolated private static func firstMatch(
        pattern: String,
        in text: String,
        options: NSRegularExpression.Options = []
    ) -> String {
        guard let expression = try? NSRegularExpression(pattern: pattern, options: options) else { return "" }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = expression.firstMatch(in: text, range: range),
              let swiftRange = Range(match.range, in: text) else { return "" }
        return String(text[swiftRange])
    }

    nonisolated private static func emailValues(in lines: [String]) -> [CardEmail] {
        guard let expression = try? NSRegularExpression(pattern: #"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}"#,
                                                        options: .caseInsensitive) else { return [] }
        var values: [CardEmail] = []
        var seen = Set<String>()
        for line in lines {
            var previousEnd = line.startIndex
            var previousKind = CardEmailKind.work
            for match in expression.matches(in: line, range: NSRange(line.startIndex..., in: line)) {
                guard let range = Range(match.range, in: line) else { continue }
                let value = String(line[range])
                let prefix = String(line[previousEnd..<range.lowerBound])
                let kind: CardEmailKind
                if containsAny(prefix, ["个人", "私人", "personal", "home"]) { kind = .personal }
                else if containsAny(prefix, ["工作", "work", "office"]) { kind = .work }
                else { kind = previousKind }
                previousKind = kind
                previousEnd = range.upperBound
                let key = kind.rawValue + ":" + CardContactNormalization.email(value)
                if seen.insert(key).inserted { values.append(CardEmail(kind: kind, value: value)) }
            }
        }
        return values
    }

    nonisolated private static func phoneValues(in lines: [String]) -> [CardPhone] {
        let pattern = #"(?<![\p{L}\d])\+?[\d(][\d()\t -]{5,}\d(?!\d)"#
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        var values: [CardPhone] = []
        var seen = Set<String>()
        for line in lines {
            if isAddressLine(line) && !containsAny(line, ["电话", "手机", "mobile", "tel", "phone", "fax"]) { continue }
            // Keep numbers embedded in emails and URLs out of the phone candidates.
            let cleaned = line.replacingOccurrences(
                of: #"(?i)[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}|(?:https?://|www\.)\S+"#,
                with: "", options: .regularExpression
            )
            var previousEnd = cleaned.startIndex
            var previousKind: CardPhoneKind?
            for match in expression.matches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned)) {
                guard let range = Range(match.range, in: cleaned) else { continue }
                let value = String(cleaned[range]).trimmingCharacters(in: .whitespacesAndNewlines)
                let digits = CardContactNormalization.digits(value)
                guard (7...15).contains(digits.count) else { continue }
                let prefix = String(cleaned[previousEnd..<range.lowerBound])
                let kind: CardPhoneKind
                if isFaxPhoneLine(prefix) { kind = .fax }
                else if isMobilePhoneLine(prefix) { kind = .mobile }
                else if isOfficePhoneLine(prefix) { kind = .office }
                else if let previousKind { kind = previousKind }
                else if isMobilePhoneLine(value) || values.isEmpty { kind = .mobile }
                else { kind = .other }
                previousKind = kind
                previousEnd = range.upperBound
                let key = kind.rawValue + ":" + digits
                if seen.insert(key).inserted { values.append(CardPhone(kind: kind, value: value)) }
            }
        }
        return values
    }

    nonisolated private static func isMobilePhoneLine(_ line: String) -> Bool {
        containsAny(line, ["手机", "移动", "mobile", "cell"]) ||
            line.range(of: #"(?i)(?:^|[\s/;|])M\s*[:：]"#, options: .regularExpression) != nil ||
            line.range(of: #"(?:\+?86[\s-]?)?1[3-9]\d(?:[\s-]?\d){8}"#, options: .regularExpression) != nil
    }

    nonisolated private static func isOfficePhoneLine(_ line: String) -> Bool {
        (containsAny(line, ["座机", "办公", "office", "offce", "offlce", "work", "direct", "电话", "phone", "tel"])
            || line.range(of: #"(?i)(?:^|[\s/;|])T\s*[:：]"#, options: .regularExpression) != nil)
            && !isMobilePhoneLine(line)
            && !isFaxPhoneLine(line)
    }

    nonisolated private static func isFaxPhoneLine(_ line: String) -> Bool {
        containsAny(line, ["传真", "fax"]) ||
            line.range(of: #"(?i)(?:^|[\s/;|])F\s*[:：]"#, options: .regularExpression) != nil
    }

    nonisolated private static func isCompanyLine(_ line: String) -> Bool {
        containsAny(line, [
            "公司", "集团", "工作室", "事务所", "科技", "大学", "学院", "实验室", "研究所", "中心", "咨询",
            " inc", "inc.", " llc", "ltd", "studio", "company", "corporation", "university",
            "lab", "labs", "works", "consulting", "ventures", "systems", "design", "mobile",
            "network", "networks", "center", "centre", "agency", "solutions"
        ])
    }

    nonisolated private static func isJobTitleLine(_ line: String) -> Bool {
        containsAny(line, [
            "经理", "总监", "设计师", "工程师", "顾问", "主管", "创始人", "教授", "研究员", "分析师", "开发",
            "founder", "director", "manager", "designer", "engineer", "consultant", "president", "professor",
            "analyst", "advisor", "lead", "researcher", "developer", "account", "technical", "ceo", "cto"
        ])
    }

    nonisolated private static func isAddressLine(_ line: String) -> Bool {
        containsAny(line, [
            "地址", "省", "市", "区", "县", "路", "街", "道", "号",
            "address", "street", " road", " avenue", " ave", " boulevard", " blvd", "suite", "room"
        ])
    }

    nonisolated private static func isContactOnlyLine(_ line: String) -> Bool {
        if containsAny(line, ["邮箱", "email", "网址", "website", "web:", "web："]) {
            return true
        }
        let digitCount = line.filter(\.isNumber).count
        return digitCount >= 5 && containsAny(
            line,
            ["电话", "手机", "传真", "mobile", "phone", "office", "work", "tel", "fax"]
        )
    }

    nonisolated private static func mergedBilingualName(
        startingWith firstLine: String,
        in lines: [String],
        excluding excludedLines: [String]
    ) -> String {
        guard !firstLine.isEmpty,
              let firstIndex = lines.firstIndex(of: firstLine),
              firstIndex + 1 < lines.count else { return firstLine }
        let nextLine = lines[firstIndex + 1]
        guard !excludedLines.contains(nextLine),
              isPlausibleName(nextLine),
              firstLine.count <= 30,
              nextLine.count <= 12,
              usesLatinLetters(firstLine) != usesLatinLetters(nextLine) else { return firstLine }
        return "\(firstLine) \(nextLine)"
    }

    nonisolated private static func usesLatinLetters(_ text: String) -> Bool {
        text.unicodeScalars.contains { scalar in
            (65...90).contains(scalar.value) || (97...122).contains(scalar.value)
        }
    }

    nonisolated private static func isPlausibleName(_ line: String) -> Bool {
        let count = line.count
        guard (2...40).contains(count) else { return false }
        guard asciiDigitCount(in: line) == 0 else { return false }
        return !isCompanyLine(line) && !isJobTitleLine(line) && !isAddressLine(line)
    }

    nonisolated private static func isPlausibleCompanyFallback(_ line: String) -> Bool {
        let count = line.count
        return (2...60).contains(count)
            && asciiDigitCount(in: line) < 3
            && !isJobTitleLine(line)
            && !isAddressLine(line)
            && !isContactOnlyLine(line)
    }

    nonisolated private static func asciiDigitCount(in text: String) -> Int {
        text.unicodeScalars.count { (48...57).contains($0.value) }
    }

    nonisolated private static func stripKnownLabel(_ line: String, labels: [String]) -> String {
        guard let separator = line.firstIndex(where: { $0 == ":" || $0 == "：" }) else {
            return line.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let prefix = String(line[..<separator])
        guard containsAny(prefix, labels) else {
            return line.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return String(line[line.index(after: separator)...])
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    nonisolated private static func containsAny(_ text: String, _ needles: [String]) -> Bool {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        return needles.contains { folded.contains($0.lowercased()) }
    }
}
