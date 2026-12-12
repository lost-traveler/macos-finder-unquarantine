import Cocoa
import FinderSync

private enum L10n {
    private static var isSpanish: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("es") == true
    }

    static var menuTitle: String {
        isSpanish ? "Quitar cuarentena y abrir" : "Remove Quarantine & Open"
    }
}

final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    private var isDarkMode: Bool {
        if UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" {
            return true
        }
        return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        let menu = NSMenu(title: "")
        guard menuKind == .contextualMenuForItems else {
            return menu
        }

        let item = NSMenuItem(
            title: L10n.menuTitle,
            action: #selector(unquarantineAndOpen(_:)),
            keyEquivalent: ""
        )

        if let baseIcon = NSImage(systemSymbolName: "lock.open", accessibilityDescription: L10n.menuTitle) {
            let color: NSColor = isDarkMode ? .white : .black
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
                .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
            let icon = baseIcon.withSymbolConfiguration(config) ?? baseIcon
            icon.isTemplate = false
            item.image = icon
        }

        menu.addItem(item)
        return menu
    }

    @objc private func unquarantineAndOpen(_ sender: AnyObject?) {
        guard let urls = FIFinderSyncController.default().selectedItemURLs(), !urls.isEmpty else {
            return
        }

        let paths = urls.map(\.path)
        guard let jsonData = try? JSONEncoder().encode(paths) else {
            return
        }

        let payload = jsonData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        var components = URLComponents()
        components.scheme = "unquarantineopen"
        components.host = "run"
        components.queryItems = [URLQueryItem(name: "payload", value: payload)]

        if let actionURL = components.url {
            NSWorkspace.shared.open(actionURL)
        }
    }
}
