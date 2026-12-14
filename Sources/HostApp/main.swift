import Cocoa

private enum L10n {
    private static var isSpanish: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("es") == true
    }

    static var quarantineErrorTitle: String {
        isSpanish ? "No se pudo quitar la cuarentena" : "Could Not Remove Quarantine"
    }

    static func quarantineErrorMessage(fileName: String, error: String) -> String {
        isSpanish ? "Error en \(fileName):\n\(error)" : "Error on \(fileName):\n\(error)"
    }

    static var openErrorTitle: String {
        isSpanish ? "No se pudo abrir el elemento" : "Could Not Open Item"
    }

    static var okButton: String {
        isSpanish ? "Aceptar" : "OK"
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var handledURL = false

    private static let scriptInterpreters: [String: String] = [
        "sh": "/bin/sh",
        "zsh": "/bin/zsh",
        "bash": "/bin/bash",
        "fish": "/usr/bin/env fish",
        "py": "/usr/bin/env python3",
        "rb": "/usr/bin/env ruby",
        "pl": "/usr/bin/env perl"
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if !self.handledURL {
                NSApp.terminate(nil)
            }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        handledURL = true

        for url in urls {
            guard url.scheme == "unquarantineopen",
                  let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  let payloadItem = components.queryItems?.first(where: { $0.name == "payload" }),
                  let encoded = payloadItem.value,
                  let data = Data(base64Encoded: Self.fromBase64URL(encoded)),
                  let paths = try? JSONDecoder().decode([String].self, from: data) else {
                continue
            }

            processPaths(paths)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            NSApp.terminate(nil)
        }
    }

    private func processPaths(_ paths: [String]) {
        for path in paths {
            let xattrResult = runProcess("/usr/bin/xattr", arguments: ["-cr", path])
            if xattrResult.status != 0 {
                let fileName = URL(fileURLWithPath: path).lastPathComponent
                showAlert(
                    title: L10n.quarantineErrorTitle,
                    message: L10n.quarantineErrorMessage(fileName: fileName, error: xattrResult.stderr)
                )
                continue
            }

            let fileURL = URL(fileURLWithPath: path)
            if isTerminalScript(fileURL) {
                launchScriptInTerminal(fileURL)
            } else {
                openWithWorkspace(fileURL)
            }
        }
    }

    private func isTerminalScript(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              !isDirectory.boolValue else {
            return false
        }

        let ext = url.pathExtension.lowercased()
        if ext == "command" || Self.scriptInterpreters[ext] != nil {
            return true
        }

        // Extensionless text files starting with a shebang (#!)
        if ext.isEmpty, hasShebang(url) {
            return true
        }

        return false
    }

    private func hasShebang(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return false
        }
        defer { try? handle.close() }
        let prefix = (try? handle.read(upToCount: 2)) ?? Data()
        return prefix == Data([0x23, 0x21]) // "#!"
    }

    private func ensureExecutable(_ url: URL) {
        if !FileManager.default.isExecutableFile(atPath: url.path) {
            _ = runProcess("/bin/chmod", arguments: ["+x", url.path])
        }
    }

    private func launchScriptInTerminal(_ url: URL) {
        let ext = url.pathExtension.lowercased()

        if ext == "command" || hasShebang(url) {
            ensureExecutable(url)
            let result = runProcess("/usr/bin/open", arguments: ["-a", "Terminal", url.path])
            if result.status != 0 {
                showAlert(
                    title: L10n.openErrorTitle,
                    message: "\(url.lastPathComponent): \(result.stderr)"
                )
            }
            return
        }

        // Script without a #! shebang: wrap in a temporary .command launcher
        let interpreter = Self.scriptInterpreters[ext] ?? "/bin/zsh"
        let quotedDir = shellQuote(url.deletingLastPathComponent().path)
        let quotedFile = shellQuote(url.path)
        let launcherContent = """
        #!/bin/zsh
        cd \(quotedDir) || exit 1
        \(interpreter) \(quotedFile)
        """

        let launcherURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("unquarantine-\(UUID().uuidString).command")

        do {
            try launcherContent.write(to: launcherURL, atomically: true, encoding: .utf8)
            ensureExecutable(launcherURL)
            let result = runProcess("/usr/bin/open", arguments: ["-a", "Terminal", launcherURL.path])
            if result.status != 0 {
                showAlert(
                    title: L10n.openErrorTitle,
                    message: "\(url.lastPathComponent): \(result.stderr)"
                )
            }
        } catch {
            showAlert(
                title: L10n.openErrorTitle,
                message: "\(url.lastPathComponent): \(error.localizedDescription)"
            )
        }
    }

    private func openWithWorkspace(_ fileURL: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        let semaphore = DispatchSemaphore(value: 0)

        NSWorkspace.shared.open(fileURL, configuration: config) { _, error in
            if let error = error {
                DispatchQueue.main.async {
                    self.showAlert(
                        title: L10n.openErrorTitle,
                        message: "\(fileURL.lastPathComponent): \(error.localizedDescription)"
                    )
                }
            }
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 5.0)
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func runProcess(_ launchPath: String, arguments: [String]) -> (status: Int32, stderr: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments

        let errorPipe = Pipe()
        process.standardError = errorPipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return (1, error.localizedDescription)
        }

        let errData = errorPipe.fileHandleForReading.readDataToEndOfFile()
        let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return (process.terminationStatus, errText)
    }

    private func showAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L10n.okButton)
        alert.runModal()
    }

    private static func fromBase64URL(_ value: String) -> String {
        var base64 = value
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        return base64
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
