import SwiftUI

/// Settings, shown from the gear button at the top right of the window (or ⌘,).
/// Each one is also in the View menu and is remembered between launches.
struct SettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Settings").font(.headline)

            section("Color theme") {
                Picker("Color theme", selection: Binding(get: { state.theme }, set: { state.setTheme($0) })) {
                    Text("Automatic (follows light or dark mode)").tag(EditorTheme?.none)
                    Divider()
                    ForEach(EditorTheme.all) { Text($0.name).tag(Optional($0)) }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity)
            }

            section("Editor") {
                toggle("Word wrap", isOn: state.wordWrap, action: state.toggleWordWrap)
                toggle("Document map", isOn: state.showsMinimap, action: state.toggleMinimap)
                toggle("Change history in the margin", isOn: state.showsChangeHistory, action: state.toggleChangeHistory)
            }

            section("Text size") {
                HStack(spacing: 8) {
                    Button { state.zoom(by: -1) } label: { Image(systemName: "textformat.size.smaller") }
                        .disabled(state.fontSize <= AppState.fontSizes.lowerBound)
                        .help("Zoom Out (⌘-)")
                    Text("\(Int(state.fontSize)) pt")
                        .monospacedDigit()
                        .frame(minWidth: 44)
                    Button { state.zoom(by: 1) } label: { Image(systemName: "textformat.size.larger") }
                        .disabled(state.fontSize >= AppState.fontSizes.upperBound)
                        .help("Zoom In (⌘=)")
                    Spacer()
                    Button("Reset", action: state.resetZoom)
                        .disabled(state.fontSize == AppState.defaultFontSize)
                }
            }

            section("Panels") {
                toggle("Terminal", isOn: state.showsTerminal, action: state.toggleTerminal)
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }

    private func toggle(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            Toggle(title, isOn: Binding(get: { isOn }, set: { if $0 != isOn { action() } }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
    }
}
