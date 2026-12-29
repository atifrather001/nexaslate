<p align="center"><img src="docs/icon.png" width="128" alt="Nexaslate icon"></p>

# Nexaslate

**[Download Nexaslate](https://atifrather001.github.io/nexaslate/)**

Nexaslate is a free, open source text and code editor for Mac, made for people who miss Notepad++ on macOS. It's a fast, native app written in Swift with AppKit and SwiftUI, for Apple silicon and Intel.

![Nexaslate in dark mode with a split view, document map and change history](docs/slate-dark.png)

## Features

- **Tabs** with unsaved-change dots, and your files reopened at launch
- **Syntax highlighting** for 33 languages, including Swift, Python, JavaScript, TypeScript, C, C++, C#, Go, Rust, Java, Bash, PowerShell, Windows Batch, SQL, HTML, CSS, JSON, YAML, Markdown, Dockerfile and INI, with a Language menu to pick one yourself
- **Find and replace** with match case, whole word, regular expressions (`$1` and `\n` in replacements) and wrap around
- **Split view**: the same file or two different files, side by side or stacked
- **Document map** (minimap) beside each pane; click it to scroll, with TODO and FIXME ticks
- **Line operations** like Notepad++'s: duplicate, delete, move, join, sort, reverse, remove duplicates or empty lines, and trim
- **Change history** in the margin: orange for unsaved edits, green once saved
- **Git**: branch and changed-line counts, marks in the margin, a changes view, and a Git menu to commit chosen files, push, pull (fast-forward only), fetch, and switch or create branches
- **Terminal panel** at the bottom of the window (⌃\`), opening in the current file's folder and running your own shell
- **Macros**: record typing and editing keys, play them back many times, and save them
- **Status bar** with line and column, line count, and the number of characters selected (or on the current line)
- **Settings** under the gear at the top right of the window, and **About** beside it
- **Color themes** in Settings, such as Dracula, Monokai, Nord, Solarized, GitHub and Tokyo Night, or Automatic to follow light and dark mode
- Go to Line, zoom, recent files, word wrap and line numbers
- Careful with your files: keeps their encoding (UTF-8, UTF-8 with BOM, UTF-16, Windows-1252), line endings (LF, CRLF, CR, even mixed), symlinks and permissions, and warns if another app changed a file before you save

![Nexaslate in light mode with find and replace](docs/slate-light.png)

## Install

1. Download `Nexaslate-<version>.dmg` from [Releases](../../releases).
2. Open it and drag **Nexaslate** onto **Applications**.
3. Open Nexaslate. Because it isn't signed with an Apple Developer ID yet, macOS will stop it the first time:
   - Open **System Settings > Privacy & Security**, scroll down to the message about Nexaslate, and click **Open Anyway**.
   - Confirm, and Nexaslate opens normally from then on.

To update later, choose **Nexaslate > Check for Updates…**. It downloads the newest version, checks the file is intact and opens it; quit Nexaslate, then drag the new one onto **Applications** and choose **Replace**. Nexaslate only contacts GitHub for this when you click. Versions up to 1.3.0 open the Releases page instead.

Requires macOS 14 Sonoma or later, on Apple silicon or Intel.

## Keyboard shortcuts

| Action | Shortcut |
|---|---|
| New, Open, Save, Save As, Save All | ⌘N, ⌘O, ⌘S, ⇧⌘S, ⌥⌘S |
| Close tab | ⌘W |
| Settings | ⌘, |
| Find, Replace, Find next / previous | ⌘F, ⌥⌘F, ⌘G / ⇧⌘G |
| Go to line | ⌘L |
| Duplicate line, delete line | ⌘D, ⇧⌘K |
| Move line up / down, join lines | ⌃⌘↑ / ⌃⌘↓, ⌃⌘J |
| Split editor | ⌘\\ |
| Document map, word wrap | ⌥⌘M, ⌥Z |
| Zoom in / out / actual size | ⌘=, ⌘-, ⌘0 |
| Show changes since last commit | ⇧⌘D |
| Record macro, play macro | ⌃⌘R, ⌃⌘P |
| Git commit, push, pull, switch branch | ⌥⌘K, ⇧⌥⌘P, ⇧⌥⌘L, ⇧⌥⌘B |
| Terminal, terminal in file's folder | ⌃\`, ⌃⇧\` |
| Next / previous tab | ⇧⌘] / ⇧⌘[ |

## Build from source

You need Xcode 15 or later.

```bash
git clone https://github.com/atifrather001/nexaslate.git
cd nexaslate
swift build                 # or open Package.swift in Xcode and press ⌘R
swift test
./Scripts/build-app.sh      # makes .build/app/Nexaslate.app
./Scripts/make-dmg.sh       # makes ../Nexaslate-<version>.dmg
./Scripts/make-icon.sh      # remakes the app icon from Resources/AppIcon-source.png
```

`swift build` works with only the Command Line Tools; the tests and the universal app need Xcode.

## Credits

- [Highlightr](https://github.com/raspu/Highlightr) and [highlight.js](https://highlightjs.org) for syntax highlighting
- [Swift Collections](https://github.com/apple/swift-collections)
- [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) for the terminal panel
- Inspired by [Notepad++](https://notepad-plus-plus.org). Nexaslate is an independent project and isn't affiliated with Notepad++.

## License

Nexaslate (formerly Slate) is made by **NexaSecure Cloud and AI** and is free and open source under the MIT License. See [LICENSE](LICENSE).
