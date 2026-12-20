import Foundation

/// A color theme for the editor, from the highlight.js themes built into Highlightr.
/// No theme (Automatic) follows the Mac's light or dark mode.
struct EditorTheme: Identifiable, Hashable {
    /// The highlight.js theme file's name.
    let id: String
    let name: String
    let isDark: Bool

    static let automaticLight = "xcode"
    static let automaticDark = "atom-one-dark"

    static let all: [EditorTheme] = [
        EditorTheme(id: "atom-one-dark", name: "Atom One Dark", isDark: true),
        EditorTheme(id: "atom-one-light", name: "Atom One Light", isDark: false),
        EditorTheme(id: "dracula", name: "Dracula", isDark: true),
        EditorTheme(id: "github", name: "GitHub", isDark: false),
        EditorTheme(id: "github-dark", name: "GitHub Dark", isDark: true),
        EditorTheme(id: "gruvbox-dark", name: "Gruvbox Dark", isDark: true),
        EditorTheme(id: "gruvbox-light", name: "Gruvbox Light", isDark: false),
        EditorTheme(id: "monokai-sublime", name: "Monokai", isDark: true),
        EditorTheme(id: "night-owl", name: "Night Owl", isDark: true),
        EditorTheme(id: "nord", name: "Nord", isDark: true),
        EditorTheme(id: "solarized-dark", name: "Solarized Dark", isDark: true),
        EditorTheme(id: "solarized-light", name: "Solarized Light", isDark: false),
        EditorTheme(id: "tokyo-night-dark", name: "Tokyo Night", isDark: true),
        EditorTheme(id: "vs2015", name: "Visual Studio Dark", isDark: true),
        EditorTheme(id: "vs", name: "Visual Studio Light", isDark: false),
        EditorTheme(id: "xcode", name: "Xcode", isDark: false),
    ]

    static func named(_ id: String?) -> EditorTheme? { all.first { $0.id == id } }
}
