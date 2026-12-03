import AppKit

@main
struct LocalizationTests {
    static func main() {
        let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        func bundle(_ language: String) -> Bundle {
            guard let result = Bundle(url: root.appendingPathComponent("\(language).lproj")) else {
                fatalError("Missing language bundle: \(language)")
            }
            return result
        }
        let english = bundle("en")
        let ukrainian = bundle("uk")
        for (language, expectedDeveloper, expectedWebsite) in [
            (english, "Developed by Artem Bondar", "Clicklet website"),
            (ukrainian, "Розробник: Артем Бондар", "Сайт Clicklet")
        ] {
            let developer = language.localizedString(forKey: "Developed by Artem Bondar", value: nil, table: nil)
            let website = language.localizedString(forKey: "Clicklet website", value: nil, table: nil)
            precondition(developer == expectedDeveloper && website == expectedWebsite)
            let credits = AboutCredits.make(developer: developer, websiteLabel: website)
            precondition(credits.string == "\(developer)\n\(website)")
            let linkLocation = (credits.string as NSString).range(of: website).location
            precondition(credits.attribute(.link, at: linkLocation, effectiveRange: nil) as? URL == AboutCredits.website)
            precondition(AboutCredits.website.absoluteString == "https://clicklet.artembondar.dev/")
        }
        for language in [english, ukrainian] {
            precondition(language.localizedString(forKey: "Clicklet", value: nil, table: nil) == "Clicklet")
        }
        let key = "New Folder"
        precondition(english.localizedString(forKey: key, value: nil, table: nil) == "New Folder")
        precondition(ukrainian.localizedString(forKey: key, value: nil, table: nil) == "Нова папка")
        let pattern = ukrainian.localizedString(forKey: "Could not save folder access: %@", value: nil, table: nil)
        precondition(String(format: pattern, "example").contains("example"))
        for language in [english, ukrainian] {
            for label in ["Check access for %@", "Remove access for %@"] {
                let translation = language.localizedString(forKey: label, value: nil, table: nil)
                precondition(String(format: translation, "/Test Folder").contains("/Test Folder"))
            }
        }
        print("PASS: language bundle lookup and formatted translation")
    }
}
