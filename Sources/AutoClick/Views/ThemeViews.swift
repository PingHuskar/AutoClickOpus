import SwiftUI

struct ThemeGallery: View {
    @EnvironmentObject private var themes: ThemeStore
    @Environment(\.theme) private var theme
    var columns = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Themes").font(theme.font(15, .bold))
                Spacer()
                Text("⌘[  ⌘]").font(theme.font(11, .medium).monospaced()).foregroundStyle(theme.textMuted)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columns), spacing: 12) {
                ForEach(Theme.all) { t in
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { themes.current = t }
                    } label: {
                        ThemeSwatch(swatch: t, selected: t == themes.current)
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }
}

struct ThemeSwatch: View {
    @Environment(\.theme) private var current
    let swatch: Theme
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                ThemeBackground(theme: swatch)
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(swatch.accentGradient)
                        Image(systemName: "cursorarrow.click.2")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(swatch.onAccent)
                    }
                    .frame(width: 32, height: 32)
                    .shadow(color: swatch.accent.opacity(0.5), radius: 6)
                    VStack(alignment: .leading, spacing: 5) {
                        Capsule().fill(swatch.text.opacity(0.85)).frame(width: 52, height: 5)
                        Capsule().fill(swatch.textMuted.opacity(0.7)).frame(width: 34, height: 5)
                        HStack(spacing: 3) {
                            Capsule().fill(swatch.accent).frame(width: 16, height: 6)
                            Capsule().fill(swatch.control).frame(width: 16, height: 6)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
            }
            .frame(height: 66)
            .environment(\.colorScheme, swatch.appearance == .aqua ? .light : .dark)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? current.accent : current.stroke, lineWidth: selected ? 2 : 1)
            )

            HStack(spacing: 4) {
                Text(swatch.name)
                    .font(.system(size: 12, weight: .semibold, design: swatch.fontDesign))
                    .foregroundStyle(current.text)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(current.accent)
                }
            }
            Text(swatch.tagline)
                .font(.system(size: 10.5))
                .foregroundStyle(current.textMuted)
                .lineLimit(1)
        }
        .contentShape(Rectangle())
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var themes: ThemeStore

    var body: some View {
        let theme = themes.current
        VStack(alignment: .leading, spacing: 16) {
            ThemeGallery(columns: 3)
            Card(title: "Behavior", icon: "gearshape.fill") {
                row("Show menu bar icon", "Start, stop and switch themes from the menu bar", store.binding(\.showMenuBarIcon))
                Divider().overlay(theme.stroke)
                row("Animate Dock icon", "The Dock icon reflects clicking, waiting and paused states", store.binding(\.animateDockIcon))
            }
        }
        .padding(20)
        .frame(width: 560)
        .background(ThemeBackground(theme: theme))
        .environment(\.theme, theme)
        .fontDesign(theme.fontDesign)
        .foregroundStyle(theme.text)
    }

    private func row(_ title: String, _ subtitle: String, _ binding: Binding<Bool>) -> some View {
        ToggleRow(title: title, subtitle: subtitle, isOn: binding) { EmptyView() }
    }
}

struct MenuBarContent: View {
    @EnvironmentObject private var engine: ClickEngine
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var themes: ThemeStore

    var body: some View {
        Text(statusText)
        Button(engine.isRunning ? "Stop Clicking" : "Start Clicking") { engine.toggle() }
        Divider()
        Picker("Theme", selection: themes.idBinding) {
            ForEach(Theme.all) { Text($0.name).tag($0.id) }
        }
        Toggle("Advanced Mode", isOn: store.binding(\.advanced))
            .disabled(engine.isRunning)
        Divider()
        Button("Show AutoClick Window") { AppModel.shared.showMainWindow() }
        SettingsLink { Text("Settings…") }
        Divider()
        Button("Quit AutoClick") { NSApp.terminate(nil) }
    }

    private var statusText: String {
        switch engine.phase {
        case .idle: engine.message
        case .waiting: "Starting in \(engine.countdown ?? 0)s"
        case .clicking: "Clicking — \(engine.clicks.formatted()) clicks"
        case .paused(let r): "Paused (\(r.description))"
        }
    }
}
