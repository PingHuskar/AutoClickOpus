import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var engine: ClickEngine
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var themes: ThemeStore
    @EnvironmentObject private var permissions: PermissionMonitor
    @Environment(\.openWindow) private var openWindow

    private let columnWidth: CGFloat = 384

    var body: some View {
        let theme = themes.current
        VStack(spacing: 14) {
            HeaderBar()
            if !permissions.isTrusted {
                PermissionBanner()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if store.advanced {
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 14) {
                        HeroSection()
                        StatsRow()
                        ShortcutCard()
                    }
                    .frame(width: columnWidth)
                    VStack(spacing: 14) {
                        ClickCard()
                        TimingCard()
                        ConditionsCard()
                    }
                    .frame(width: columnWidth)
                }
            } else {
                VStack(spacing: 14) {
                    HeroSection()
                    StatsRow()
                    ClickCard()
                    ShortcutCard()
                }
                .frame(width: columnWidth)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 2)
        .padding(.bottom, 18)
        .fixedSize()
        // Draw into the (hidden) title bar so the header shares a row with the traffic lights.
        .ignoresSafeArea(.container, edges: .top)
        .background(ThemeBackground(theme: theme))
        .environment(\.theme, theme)
        .fontDesign(theme.fontDesign)
        .foregroundStyle(theme.text)
        .tint(theme.accent)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: store.advanced)
        .animation(.easeInOut(duration: 0.25), value: theme)
        .animation(.easeInOut(duration: 0.2), value: permissions.isTrusted)
        .background(WindowConfigurator { window in
            window.isMovableByWindowBackground = true
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            AppModel.shared.mainWindow = window
        })
        .onAppear {
            AppModel.shared.openMainWindow = { openWindow(id: "main") }
        }
    }
}

// MARK: - Header

private struct HeaderBar: View {
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var engine: ClickEngine
    @EnvironmentObject private var themes: ThemeStore
    @Environment(\.theme) private var theme
    @StateObject private var showThemes = ViewFlag()

    var body: some View {
        HStack(spacing: 10) {
            // Leave room for the traffic-light buttons.
            Color.clear.frame(width: 58, height: 1)
            HStack(spacing: 6) {
                Image(systemName: "cursorarrow.click.2")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.accentGradient)
                Text("AutoClick")
                    .font(theme.font(14, .bold))
            }
            Spacer(minLength: 8)
            Segmented(
                selection: $store.advanced,
                options: [false, true],
                label: { $0 ? "Advanced" : "Basic" },
                compact: true
            )
            .disabled(engine.isRunning)
            .help("Advanced mode adds delays, auto-stop and the stationary-mouse condition")

            Button { showThemes.value.toggle() } label: {
                Image(systemName: "paintpalette.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.accentGradient)
                    .frame(width: 28, height: 26)
                    .background(RoundedRectangle(cornerRadius: max(3, theme.radius * 0.55), style: .continuous).fill(theme.control))
                    .overlay(RoundedRectangle(cornerRadius: max(3, theme.radius * 0.55), style: .continuous).strokeBorder(theme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Change theme (⌘] / ⌘[ to cycle)")
            .popover(isPresented: $showThemes.value, arrowEdge: .bottom) {
                ThemeGallery(columns: 2)
                    .padding(14)
                    .frame(width: 380)
                    .environmentObject(themes)
                    .environment(\.theme, theme)
            }
        }
        .frame(height: 30)
    }
}

// MARK: - Permission banner

private struct PermissionBanner: View {
    @EnvironmentObject private var permissions: PermissionMonitor
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 20))
                .foregroundStyle(theme.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text("Accessibility access needed").font(theme.font(13, .semibold))
                Text("macOS requires it before an app can post mouse clicks.")
                    .font(theme.font(11))
                    .foregroundStyle(theme.textMuted)
            }
            Spacer(minLength: 8)
            Button("Grant Access") { permissions.request() }
                .buttonStyle(ThemedButtonStyle(prominent: true))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: theme.radius, style: .continuous).fill(theme.warning.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: theme.radius, style: .continuous).strokeBorder(theme.warning.opacity(0.45), lineWidth: 1))
    }
}

// MARK: - Hero

private struct HeroSection: View {
    @EnvironmentObject private var engine: ClickEngine
    @EnvironmentObject private var store: ConfigStore
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 10) {
            PowerButton { engine.toggle() }
            StatusPill()
            if let shortcut = store.shortcut {
                HStack(spacing: 4) {
                    Text("Press")
                    Text(shortcut.display)
                        .font(theme.font(11, .bold).monospacedDigit())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(theme.control))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(theme.stroke))
                    Text("anywhere to start / stop · hold")
                    Text("fn")
                        .font(theme.font(11, .bold))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(theme.control))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(theme.stroke))
                    Text("to pause")
                }
                .font(theme.font(11))
                .foregroundStyle(theme.textMuted)
            }
        }
        .padding(.top, 4)
    }
}

private struct PowerButton: View {
    @EnvironmentObject private var engine: ClickEngine
    @Environment(\.theme) private var theme
    let action: () -> Void

    private let ring: CGFloat = 176
    private let core: CGFloat = 146

    var body: some View {
        let phase = engine.phase
        Button(action: action) {
            ZStack {
                if phase == .clicking {
                    Ripples(color: theme.accent, base: ring)
                }
                Circle()
                    .stroke(theme.control, lineWidth: 6)
                    .frame(width: ring, height: ring)
                Circle()
                    .trim(from: 0, to: ringProgress)
                    .stroke(ringStyle, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: ring, height: ring)
                    .animation(.linear(duration: 0.15), value: ringProgress)

                Circle()
                    .fill(coreFill)
                    .frame(width: core, height: core)
                    .shadow(color: glowColor.opacity(phase == .idle ? 0.45 : 0.3), radius: 22, y: 8)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0)], startPoint: .top, endPoint: .bottom),
                                lineWidth: 1
                            )
                            .frame(width: core, height: core)
                    )

                VStack(spacing: 6) {
                    if phase == .waiting, let c = engine.countdown {
                        Text("\(c)")
                            .font(theme.font(46, .bold).monospacedDigit())
                            .contentTransition(.numericText(countsDown: true))
                    } else {
                        Image(systemName: symbol)
                            .font(.system(size: 36, weight: .semibold))
                            .symbolEffect(.bounce, value: phase == .clicking)
                    }
                    Text(label)
                        .font(theme.font(12, .heavy))
                        .tracking(2.6)
                }
                .foregroundStyle(contentColor)
            }
            .frame(width: 236, height: 206)
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .help(engine.isRunning ? "Stop clicking" : "Start clicking")
        .animation(.easeInOut(duration: 0.25), value: phase)
    }

    private var ringProgress: Double {
        switch engine.phase {
        case .idle: return 1
        case .waiting: return max(0.001, engine.progress)
        case .clicking, .paused: return engine.hasLimit ? max(0.001, engine.progress) : 1
        }
    }

    private var ringStyle: AnyShapeStyle {
        switch engine.phase {
        case .idle: AnyShapeStyle(theme.accent.opacity(0.28))
        case .waiting, .paused: AnyShapeStyle(theme.warning)
        case .clicking: AnyShapeStyle(AngularGradient(colors: [theme.accent, theme.accent2, theme.accent], center: .center))
        }
    }

    private var coreFill: AnyShapeStyle {
        engine.phase == .idle ? AnyShapeStyle(theme.accentGradient) : AnyShapeStyle(theme.elevated)
    }

    private var glowColor: Color {
        switch engine.phase {
        case .waiting, .paused: theme.warning
        default: theme.accent
        }
    }

    private var contentColor: Color {
        switch engine.phase {
        case .idle: theme.onAccent
        case .waiting, .paused: theme.warning
        case .clicking: theme.accent
        }
    }

    private var symbol: String {
        switch engine.phase {
        case .idle: "cursorarrow.click.2"
        case .waiting: "timer"
        case .clicking: "stop.fill"
        case .paused: "pause.fill"
        }
    }

    private var label: String {
        switch engine.phase {
        case .idle: "START"
        case .waiting: "CANCEL"
        case .clicking: "STOP"
        case .paused: "PAUSED"
        }
    }
}

private struct Ripples: View {
    let color: Color
    let base: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = (t / 1.8 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    Circle()
                        .stroke(color.opacity((1 - p) * 0.45), lineWidth: 2)
                        .frame(width: base + p * 52, height: base + p * 52)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct StatusPill: View {
    @EnvironmentObject private var engine: ClickEngine
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
                .shadow(color: color, radius: engine.phase == .clicking ? 4 : 0)
                .symbolEffect(.pulse, isActive: engine.phase == .clicking)
            Text(text)
                .font(theme.font(12, .semibold))
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 12)
        .frame(height: 26)
        .background(Capsule().fill(theme.control))
        .overlay(Capsule().strokeBorder(theme.stroke, lineWidth: 1))
    }

    private var color: Color {
        switch engine.phase {
        case .idle: theme.textMuted
        case .waiting, .paused: theme.warning
        case .clicking: theme.accent
        }
    }

    private var text: String {
        switch engine.phase {
        case .idle: engine.message
        case .waiting: "Starting in \(engine.countdown ?? 0)s — move your cursor into place"
        case .clicking: "Clicking"
        case .paused(let reason): "Paused · \(reason.description)"
        }
    }
}

// MARK: - Stats

private struct StatsRow: View {
    @EnvironmentObject private var engine: ClickEngine

    var body: some View {
        HStack(spacing: 10) {
            StatTile(title: "Clicks", value: engine.clicks.formatted(), icon: "hand.tap.fill")
            StatTile(title: "Elapsed", value: format(engine.elapsed), icon: "clock.fill")
            StatTile(title: "Speed", value: String(format: "%.1f/s", engine.clicksPerSecond), icon: "speedometer")
        }
    }

    private func format(_ t: TimeInterval) -> String {
        let s = Int(t)
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
            : String(format: "%d:%02d", s / 60, s % 60)
    }
}

private struct StatTile: View {
    @Environment(\.theme) private var theme
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon).foregroundStyle(theme.accent)
                Text(title.uppercased()).tracking(1).foregroundStyle(theme.textMuted)
            }
            .font(theme.font(9.5, .bold))
            Text(value)
                .font(theme.font(19, .semibold).monospacedDigit())
                .foregroundStyle(theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: theme.radius, style: .continuous).fill(theme.surface))
        .overlay(RoundedRectangle(cornerRadius: theme.radius, style: .continuous).strokeBorder(theme.stroke, lineWidth: 1))
    }
}

// MARK: - Click card

private struct ClickCard: View {
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var engine: ClickEngine
    @Environment(\.theme) private var theme

    private let presets = [1, 5, 10, 20, 50, 100]

    var body: some View {
        Card(title: "Click", icon: "cursorarrow.rays") {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    label("Button")
                    Segmented(selection: $store.config.button, options: MouseButtonChoice.allCases, label: \.title, fill: true)
                }
                GridRow {
                    label("Type")
                    Segmented(selection: $store.config.kind, options: ClickKind.allCases, label: \.title, fill: true)
                }
                GridRow {
                    label("Rate")
                    HStack(spacing: 8) {
                        NumberStepper(value: $store.config.rate, range: store.config.rateUnit.range, width: 64)
                        Segmented(selection: rateUnit, options: RateUnit.allCases, label: \.short, compact: true, fill: true)
                    }
                }
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    HStack(spacing: 5) {
                        ForEach(presets, id: \.self) { p in
                            Chip(title: "\(p)/s", selected: store.config.rateUnit == .second && store.config.rate == p) {
                                store.config.rateUnit = .second
                                store.config.rate = p
                            }
                        }
                    }
                }
            }
            Text(store.config.intervalDescription)
                .font(theme.font(11))
                .foregroundStyle(theme.textMuted)
        }
        .disabled(engine.isRunning)
        .opacity(engine.isRunning ? 0.6 : 1)
    }

    /// Changing units keeps the effective speed roughly the same, clamped to the 900/s ceiling.
    private var rateUnit: Binding<RateUnit> {
        Binding(
            get: { store.config.rateUnit },
            set: { newUnit in
                let perSecond = Double(store.config.rate) / store.config.rateUnit.seconds
                let converted = Int((perSecond * newUnit.seconds).rounded())
                store.config.rateUnit = newUnit
                store.config.rate = min(max(converted, newUnit.range.lowerBound), newUnit.range.upperBound)
            }
        )
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(theme.font(12, .medium))
            .foregroundStyle(theme.textMuted)
            .frame(width: 48, alignment: .leading)
    }
}

// MARK: - Advanced cards

private struct TimingCard: View {
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var engine: ClickEngine
    @Environment(\.theme) private var theme

    var body: some View {
        Card(title: "Timing", icon: "timer") {
            ToggleRow(
                title: "Start after a delay",
                subtitle: "Time to move the cursor into place",
                isOn: $store.config.startDelayEnabled
            ) {
                HStack(spacing: 8) {
                    NumberStepper(value: $store.config.startDelay, range: 1...3600)
                    Segmented(selection: $store.config.startDelayUnit, options: TimeUnit.allCases, label: \.short, compact: true)
                    Spacer()
                }
            }
            Divider().overlay(theme.stroke)
            ToggleRow(
                title: "Stop automatically",
                subtitle: "After a number of clicks or a duration",
                isOn: $store.config.stopEnabled
            ) {
                HStack(spacing: 8) {
                    NumberStepper(value: $store.config.stopValue, range: 1...1_000_000, width: 70)
                    Segmented(selection: $store.config.stopMode, options: StopMode.allCases, label: \.short, compact: true)
                    Spacer()
                }
            }
        }
        .disabled(engine.isRunning)
        .opacity(engine.isRunning ? 0.6 : 1)
    }
}

private struct ConditionsCard: View {
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var engine: ClickEngine
    @Environment(\.theme) private var theme

    var body: some View {
        Card(title: "Conditions", icon: "hand.raised.fill") {
            ToggleRow(
                title: "Only when the mouse is still",
                subtitle: "Pauses automatically while you move the cursor",
                isOn: $store.config.stationaryEnabled
            ) {
                HStack(spacing: 8) {
                    Text("Still for at least").font(theme.font(12)).foregroundStyle(theme.textMuted)
                    NumberStepper(value: $store.config.stationarySeconds, range: 1...120, width: 44)
                    Text("seconds").font(theme.font(12)).foregroundStyle(theme.textMuted)
                    Spacer()
                }
            }
        }
        .disabled(engine.isRunning)
        .opacity(engine.isRunning ? 0.6 : 1)
    }
}

// MARK: - Shortcut

private struct ShortcutCard: View {
    @EnvironmentObject private var store: ConfigStore
    @Environment(\.theme) private var theme

    var body: some View {
        Card(title: "Controls", icon: "keyboard.fill") {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Start / stop hotkey").font(theme.font(13, .semibold))
                    Text("Works system-wide, even in other apps").font(theme.font(11)).foregroundStyle(theme.textMuted)
                }
                Spacer(minLength: 8)
                HotKeyRecorder(shortcut: $store.shortcut)
            }
            VStack(alignment: .leading, spacing: 6) {
                tip("fn", "Hold fn (🌐) to pause clicking instantly")
                tip("macwindow", "Clicks pause while the cursor is over this window")
            }
        }
    }

    private func tip(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.accent)
                .frame(width: 16)
            Text(text).font(theme.font(11)).foregroundStyle(theme.textMuted)
        }
    }
}
