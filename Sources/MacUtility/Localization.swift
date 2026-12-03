import AppKit

enum AboutCredits {
    static let website = URL(string: "https://clicklet.artembondar.dev/")!

    static func make(developer: String, websiteLabel: String) -> NSAttributedString {
        let credits = NSMutableAttributedString(string: developer + "\n")
        credits.append(NSAttributedString(string: websiteLabel, attributes: [.link: website]))
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        credits.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: credits.length))
        return credits
    }
}

enum L10n {
    static var bundle: Bundle {
        #if SWIFT_PACKAGE
        return .module
        #else
        return .main
        #endif
    }

    static func text(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func format(_ key: String, _ value: String) -> String {
        String(format: text(key), locale: .current, value)
    }
}
