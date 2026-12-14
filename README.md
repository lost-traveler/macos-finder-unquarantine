# macos-finder-unquarantine

> Strip macOS quarantine attributes (`xattr -cr`) and launch unsigned apps directly from the Finder context menu.

A lightweight macOS **Finder Sync** extension (`UnquarantineOpen.app`) that adds a **Remove Quarantine & Open** (*Quitar cuarentena y abrir*) entry to Finder's top-level context menu. Selecting one or more unsigned apps or files runs `xattr -cr` and launches them immediately without opening System Settings.

## Features

- **Run unsigned & unnotarized apps**: primary purpose—strips `com.apple.quarantine` (`xattr -cr`) from `.app` bundles (as well as `.dmg` images and other quarantined files) and launches them directly without opening System Settings → Privacy & Security.
- **Top-level Finder context menu item** via `FIFinderSync`.
- **Also executes terminal scripts**: automatically strips quarantine, sets `+x` if needed, and runs `.sh`, `.zsh`, `.bash`, `.fish`, `.py`, `.rb`, `.pl`, `.command`, and shebang (`#!`) scripts in Terminal.
- **Automatic system language**: adapts between English and Spanish based on macOS preferred language.
- **Dark & Light Mode icon**: dynamically tints the `lock.open` SF Symbol so it stays crisp in both Dark and Light menus.
- **Zero background footprint**: the unsandboxed helper app (`LSUIElement`) runs `xattr -cr`, opens the selected item(s), and exits automatically.

## Installation

### Via Homebrew

Add the tap pointing to this GitHub repository and install the cask:

```zsh
brew tap lost-traveler/macos-finder-unquarantine
brew install --cask unquarantine-open
```

The Homebrew cask automatically installs `UnquarantineOpen.app` into `/Applications`, strips quarantine attributes, registers the Finder extension with `lsregister` and `pluginkit`, and restarts Finder.

### From Source

Requires macOS 13+ and Xcode Command Line Tools (`swiftc`, `codesign`).

```zsh
./build.sh
./install.sh
```

To uninstall:

```zsh
./uninstall.sh
```

## Notes

- If the option does not appear right away, enable **UnquarantineFinderExt** in **System Settings → General → Login Items & Extensions → Finder Extensions**.
- When iCloud Drive **Desktop & Documents Folders** sync is enabled, macOS suppresses `FinderSync` extensions inside those synced folders. It works normally in `~/Downloads`, `/Applications`, and local/external drives.
