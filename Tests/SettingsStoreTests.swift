import Foundation

@main
struct SettingsStoreTests {
    static func main() throws {
        let name = "MacUtilityTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: name) else { fatalError("Cannot create isolated defaults") }
        defer { defaults.removePersistentDomain(forName: name) }
        // Settings written by previous versions must keep all existing choices.
        let legacy = Data("""
        {"folders":[],"newFile":false,"newFolder":true,"openTerminal":false}
        """.utf8)
        defaults.set(legacy, forKey: "settings.v1")
        let migrated = SettingsStore(defaults: defaults)
        precondition(!migrated.settings.newFile && migrated.settings.newFolder && !migrated.settings.openTerminal)
        precondition(migrated.settings.copyFolderPath)
        defaults.removeObject(forKey: "settings.v1")
        let store = SettingsStore(defaults: defaults)
        precondition(SettingsStore.shouldOfferFinderSetup(extensionEnabled: false, alreadyOffered: false))
        precondition(!SettingsStore.shouldOfferFinderSetup(extensionEnabled: true, alreadyOffered: false))
        precondition(!SettingsStore.shouldOfferFinderSetup(extensionEnabled: false, alreadyOffered: true))
        precondition(!store.showDockIcon, "Dock icon must default to hidden")
        store.setShowDockIcon(true)
        precondition(SettingsStore(defaults: defaults).showDockIcon, "Dock preference must persist")
        store.setShowDockIcon(false)
        precondition(!SettingsStore(defaults: defaults).showDockIcon, "Hidden Dock preference must persist")
        // Keep one controller alive across policy changes; SwiftUI scene handles
        // can become invalid when the operating system orders the window out.
        final class Controller {}
        let owner = SettingsWindowOwner<Controller>()
        weak var retained: Controller?
        do { retained = owner.getOrCreate { Controller() } }
        precondition(retained != nil, "Settings controller must be retained")
        var creations = 0
        let second = owner.getOrCreate { creations += 1; return Controller() }
        precondition(retained === second && creations == 0,
                     "Settings controller must be retained and reused")
        // Model AppKit closing the settings scene when the policy changes. The
        // deferred reopen must restore it for both directions of the toggle.
        for visible in [true, false] {
            var windowIsOpen = true
            var appliedPolicy: Bool?
            var pending: (() -> Void)?
            DockVisibility.change(visible, setPolicy: { newValue in
                appliedPolicy = newValue
                windowIsOpen = false
            }, reopenSettings: {
                windowIsOpen = true
            }, schedule: { pending = $0 })
            precondition(appliedPolicy == visible && !windowIsOpen)
            precondition(pending != nil, "Settings reopening must be scheduled")
            pending?()
            precondition(windowIsOpen, "Settings must be reopened after changing Dock visibility")
        }
        precondition(store.settings.newFile && !store.settings.newFolder && store.settings.openTerminal && store.settings.copyFolderPath,
                     "New Folder must be disabled for fresh installations")
        store.setActions(newFile: false, newFolder: true, openTerminal: false, copyFolderPath: false)
        let reloaded = SettingsStore(defaults: defaults)
        precondition(!reloaded.settings.newFile && reloaded.settings.newFolder && !reloaded.settings.openTerminal && !reloaded.settings.copyFolderPath)
        reloaded.setActions(newFile: false, newFolder: false, openTerminal: false, copyFolderPath: false)
        precondition(!SettingsStore(defaults: defaults).settings.newFolder, "An existing disabled preference must persist")
        reloaded.setActions(newFile: false, newFolder: true, openTerminal: false, copyFolderPath: false)
        let folder = SavedFolder(id: UUID(), path: "/tmp/example", bookmark: Data("invalid".utf8))
        var settings = reloaded.settings
        settings.folders = [folder]
        defaults.set(try JSONEncoder().encode(settings), forKey: "settings.v1")
        let saved = SettingsStore(defaults: defaults)
        precondition(saved.settings.folders == [folder])
        let groupName = "MacUtilitySharedTests.\(UUID().uuidString)"
        guard let shared = UserDefaults(suiteName: groupName) else { fatalError("Cannot create shared test defaults") }
        defer { shared.removePersistentDomain(forName: groupName) }
        let freshName = "MacUtilityFreshTests.\(UUID().uuidString)"
        guard let freshDefaults = UserDefaults(suiteName: freshName) else { fatalError("Cannot create fresh test defaults") }
        defer { freshDefaults.removePersistentDomain(forName: freshName) }
        let freshStore = SettingsStore(defaults: freshDefaults, sharedDefaults: shared)
        precondition(FinderConfiguration.read(from: shared)?.newFolder == false,
                     "Fresh settings must disable New Folder in the Finder configuration")
        freshStore.setActions(newFile: true, newFolder: true, openTerminal: true, copyFolderPath: true)
        precondition(FinderConfiguration.read(from: shared)?.newFolder == true,
                     "Enabling New Folder must update the Finder configuration")
        let publishing = SettingsStore(defaults: defaults, sharedDefaults: shared)
        precondition(FinderConfiguration.read(from: shared)?.roots == [folder.path])
        precondition(FinderConfiguration.read(from: shared)?.newFile == false)
        precondition(FinderConfiguration.read(from: shared)?.copyFolderPath == false)
        publishing.setActions(newFile: true, newFolder: false, openTerminal: true, copyFolderPath: true)
        precondition(FinderConfiguration.read(from: shared)?.newFolder == false)
        precondition(FinderConfiguration.read(from: shared)?.copyFolderPath == true)
        publishing.removeFolder(id: folder.id)
        precondition(FinderConfiguration.read(from: shared)?.roots == [])
        // Configuration shared with the extension contains paths, never bookmark data.
        let sharedData = shared.data(forKey: FinderConfiguration.key)!
        precondition(!String(decoding: sharedData, as: UTF8.self).contains("bookmark"))
        precondition(!saved.checkFolder(folder), "Invalid bookmark must fail safely")
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("settings-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        let file = temp.appendingPathComponent("file")
        try Data().write(to: file)
        precondition(SettingsStore.isDirectory(at: temp), "Existing folder must be accepted")
        precondition(!SettingsStore.isDirectory(at: file), "A file replacing a folder must be rejected")
        precondition(!SettingsStore.isDirectory(at: temp.appendingPathComponent("missing")), "Missing folder must be rejected")
        saved.removeFolder(id: folder.id)
        precondition(SettingsStore(defaults: defaults).settings.folders.isEmpty)
        defaults.set(Data("invalid JSON".utf8), forKey: "settings.v1")
        precondition(SettingsStore(defaults: defaults).settings == StoredSettings())
        print("PASS: settings defaults, persistence, removal and invalid bookmark handling")
    }
}
