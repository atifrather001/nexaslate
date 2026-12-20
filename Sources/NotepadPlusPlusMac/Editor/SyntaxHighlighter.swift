import AppKit
import Highlightr

/// Highlightr runs JavaScript, so it lives on one background queue.
final class SyntaxHighlighter {
    struct Span {
        let range: NSRange
        let color: NSColor
    }

    static let shared = SyntaxHighlighter()
    static let maximumLength = 300_000

    private let queue = DispatchQueue(label: "Nexaslate.highlighting", qos: .userInitiated)
    private var engine: Highlightr?
    private var themeName: String?

    /// A theme's background and plain text colors.
    struct Palette {
        let background: NSColor
        let text: NSColor
    }

    private var palettes: [String: Palette] = [:]

    func highlight(_ text: String, language: String, theme: String, completion: @escaping ([Span]) -> Void) {
        queue.async {
            let spans = self.spans(text, language: language, theme: theme)
            DispatchQueue.main.async { completion(spans) }
        }
    }

    func palette(for theme: String, completion: @escaping (Palette?) -> Void) {
        queue.async {
            let palette = self.palette(theme)
            DispatchQueue.main.async { completion(palette) }
        }
    }

    private func palette(_ theme: String) -> Palette? {
        if let palette = palettes[theme] { return palette }
        if engine == nil { engine = Highlightr() }
        guard let engine, engine.setTheme(to: theme) else { return nil }
        themeName = theme
        let background = engine.theme.themeBackgroundColor ?? .textBackgroundColor
        // The color highlight.js gives text that isn't a keyword, string or the like.
        let sample = engine.highlight("plain", as: "plaintext")
        let text = sample.flatMap { $0.length > 0 ? $0.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor : nil }
        let palette = Palette(background: background, text: text ?? .textColor)
        palettes[theme] = palette
        return palette
    }

    private func spans(_ text: String, language: String, theme: String) -> [Span] {
        if engine == nil { engine = Highlightr() }
        guard let engine else { return [] }
        if themeName != theme, engine.setTheme(to: theme) { themeName = theme }
        // If the output length differs, its ranges don't apply to the text being edited.
        guard let result = engine.highlight(text, as: language),
              result.length == (text as NSString).length else { return [] }

        var spans: [Span] = []
        let all = NSRange(location: 0, length: result.length)
        result.enumerateAttribute(.foregroundColor, in: all) { value, range, _ in
            if let color = value as? NSColor { spans.append(Span(range: range, color: color)) }
        }
        return spans
    }
}
