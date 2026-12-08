import Foundation

nonisolated struct CardContactAction: Equatable, Identifiable, Sendable {
    enum Kind: String, Sendable { case phone, email, website, address }
    let kind: Kind
    let value: String
    var id: String { kind.rawValue + ":" + value }

    var title: String {
        switch kind {
        case .phone: "拨打电话"
        case .email: "发送邮件"
        case .website: "打开网站"
        case .address: "在地图中查看"
        }
    }

    var url: URL? {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
        var components = URLComponents()
        switch kind {
        case .phone:
            let separators = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "()-–—."))
            let number = String(text.unicodeScalars.filter { !separators.contains($0) })
            guard number.contains(where: { $0.isASCII && $0.isNumber }),
                  number.allSatisfy({ "0123456789+*#".contains($0) }),
                  number.filter({ $0 == "+" }).count <= 1,
                  !number.contains("+") || number.first == "+" else { return nil }
            components.scheme = "tel"
            components.path = number
        case .email:
            let parts = text.split(separator: "@", omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."),
                  !text.contains(where: \.isWhitespace),
                  !parts[1].contains(where: { "/?#:<>".contains($0) }),
                  !text.contains("<"), !text.contains(">") else { return nil }
            components.scheme = "mailto"
            components.path = text
        case .website:
            let lower = text.lowercased()
            let candidate: String
            if lower.hasPrefix("https://") || lower.hasPrefix("http://") { candidate = text }
            else {
                // A host with an optional numeric port may omit https. Other
                // explicit schemes must never become executable links.
                let authority = text.split(separator: "/", maxSplits: 1).first.map(String.init) ?? text
                if let colon = authority.firstIndex(of: ":") {
                    let host = authority[..<colon], port = authority[authority.index(after: colon)...]
                    guard host.contains("."), !port.isEmpty, port.allSatisfy(\.isNumber) else { return nil }
                }
                guard !text.contains("://"), !text.hasPrefix("//") else { return nil }
                candidate = "https://" + text
            }
            guard let web = URLComponents(string: candidate),
                  let scheme = web.scheme?.lowercased(), ["http", "https"].contains(scheme),
                  let host = web.host, !host.isEmpty, !host.contains(where: \.isWhitespace),
                  web.user == nil, web.password == nil else { return nil }
            return web.url
        case .address:
            components.scheme = "https"
            components.host = "maps.apple.com"
            components.path = "/"
            components.queryItems = [URLQueryItem(name: "q", value: text)]
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        return components.url
    }
}

nonisolated struct CardContactActionFailure: Identifiable, Sendable {
    let id = UUID()
    let action: CardContactAction
    let message: String
}

enum CardContactActionDispatcher {
    @MainActor
    static func perform(
        _ action: CardContactAction,
        isSimulator: Bool,
        open: (URL) async -> Bool
    ) async -> CardContactActionFailure? {
        guard let url = action.url else {
            return CardContactActionFailure(action: action, message: "内容为空或格式无法打开。可以复制原文，或返回编辑名片。")
        }
        if action.kind == .phone && isSimulator {
            return CardContactActionFailure(action: action, message: "iPhone 模拟器无法拨打电话。可以复制号码，或在支持通话的真机上打开。")
        }
        guard await open(url) else {
            return CardContactActionFailure(action: action, message: "系统未能打开此内容。请检查是否有可用的应用，或复制内容后手动使用。")
        }
        // Returning from a system application is not proof that a call or mail
        // was sent. The detail page stays in place without a success claim.
        return nil
    }
}
