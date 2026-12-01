import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Background

struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .underWindowBackground

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .followsWindowActiveState
        return v
    }

    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

struct ThemeBackground: View {
    let theme: Theme

    var body: some View {
        ZStack {
            if theme.usesMaterial {
                VisualEffectBackground()
            } else {
                LinearGradient(colors: theme.background, startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            RadialGradient(
                colors: [theme.glow.opacity(theme.glowStrength), theme.glow.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.12), startRadius: 0, endRadius: 360
            )
            TextureView(texture: theme.texture, color: theme.accent)
        }
        .ignoresSafeArea()
    }
}

private struct TextureView: View {
    let texture: ThemeTexture
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            switch texture {
            case .none:
                break
            case .scanlines:
                var y: CGFloat = 0
                while y < size.height {
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.black.opacity(0.35)))
                    y += 3
                }
            case .dots:
                let step: CGFloat = 22
                for x in stride(from: step / 2, to: size.width, by: step) {
                    for y in stride(from: step / 2, to: size.height, by: step) {
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 0.7, y: y - 0.7, width: 1.4, height: 1.4)), with: .color(color.opacity(0.10)))
                    }
                }
            case .grid:
                // Perspective "outrun" grid fading toward the horizon.
                let horizon = size.height * 0.55
                let vanishing = CGPoint(x: size.width / 2, y: horizon)
                var path = Path()
                for i in -14...14 {
                    let x = size.width / 2 + CGFloat(i) * 70
                    path.move(to: vanishing)
                    path.addLine(to: CGPoint(x: x, y: size.height))
                }
                var d: CGFloat = 6
                while horizon + d < size.height {
                    path.move(to: CGPoint(x: 0, y: horizon + d))
                    path.addLine(to: CGPoint(x: size.width, y: horizon + d))
                    d *= 1.35
                }
                ctx.clip(to: Path(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)))
                ctx.stroke(path, with: .linearGradient(
                    Gradient(colors: [color.opacity(0), color.opacity(0.22)]),
                    startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: size.height)
                ), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Card

struct Card<Content: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    let icon: String
    var trailing: AnyView? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .foregroundStyle(theme.accent)
                Text(title.uppercased())
                    .tracking(1.3)
                    .foregroundStyle(theme.textMuted)
                Spacer(minLength: 0)
                trailing
            }
            .font(theme.font(10.5, .bold))
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: theme.radius, style: .continuous)
                .fill(theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.radius, style: .continuous)
                .strokeBorder(theme.stroke, lineWidth: 1)
        )
    }
}

// MARK: - Segmented control

struct Segmented<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String
    var icon: ((Value) -> String)? = nil
    var compact = false
    var fill = false
    @Namespace private var ns

    var body: some View {
        let r = max(3, theme.radius * 0.55)
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) { selection = option }
                } label: {
                    HStack(spacing: 4) {
                        if let name = icon?(option) { Image(systemName: name) }
                        Text(label(option)).lineLimit(1)
                    }
                    .font(theme.font(compact ? 11 : 12, .semibold))
                    .padding(.horizontal, compact ? 8 : 10)
                    .frame(maxWidth: fill ? .infinity : nil)
                    .frame(height: compact ? 22 : 26)
                    .foregroundStyle(selected ? theme.onAccent : theme.textMuted)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: r, style: .continuous)
                                .fill(theme.accentGradient)
                                .shadow(color: theme.accent.opacity(0.35), radius: 6, y: 2)
                                .matchedGeometryEffect(id: "selection", in: ns)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: r + 2, style: .continuous).fill(theme.control))
        .overlay(RoundedRectangle(cornerRadius: r + 2, style: .continuous).strokeBorder(theme.stroke, lineWidth: 1))
        .opacity(isEnabled ? 1 : 0.6)
    }
}

// MARK: - Switch

struct ThemedSwitch: View {
    @Environment(\.theme) private var theme
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? AnyShapeStyle(theme.accentGradient) : AnyShapeStyle(theme.control))
                    .overlay(Capsule().strokeBorder(theme.stroke, lineWidth: 1))
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    .padding(3)
            }
            .frame(width: 38, height: 22)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

struct ToggleRow<Detail: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    @ViewBuilder var detail: Detail

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(theme.font(13, .semibold)).foregroundStyle(theme.text)
                    Text(subtitle).font(theme.font(11)).foregroundStyle(theme.textMuted)
                }
                Spacer(minLength: 8)
                ThemedSwitch(isOn: $isOn)
            }
            if isOn {
                detail
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

// MARK: - Number stepper

struct NumberStepper: View {
    @Environment(\.theme) private var theme
    @Binding var value: Int
    var range: ClosedRange<Int>
    var width: CGFloat = 60

    var body: some View {
        HStack(spacing: 0) {
            stepButton("minus") { value = max(range.lowerBound, value - 1) }
            TextField("", value: Binding(
                get: { value },
                set: { value = min(max($0, range.lowerBound), range.upperBound) }
            ), format: .number)
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .font(theme.font(13, .semibold).monospacedDigit())
            .foregroundStyle(theme.text)
            .focusEffectDisabled()
            .frame(width: width)
            stepButton("plus") { value = min(range.upperBound, value + 1) }
        }
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: max(3, theme.radius * 0.55), style: .continuous).fill(theme.control))
        .overlay(RoundedRectangle(cornerRadius: max(3, theme.radius * 0.55), style: .continuous).strokeBorder(theme.stroke, lineWidth: 1))
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .frame(width: 26, height: 28)
                .foregroundStyle(theme.textMuted)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }
}

// MARK: - Chip

struct Chip: View {
    @Environment(\.theme) private var theme
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(theme.font(11, .semibold).monospacedDigit())
                .padding(.horizontal, 9)
                .frame(height: 22)
                .foregroundStyle(selected ? theme.accent : theme.textMuted)
                .background(Capsule().fill(selected ? theme.accent.opacity(0.15) : theme.control))
                .overlay(Capsule().strokeBorder(selected ? theme.accent.opacity(0.6) : theme.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Button styles

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct ThemedButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(theme.font(12, .semibold))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .foregroundStyle(prominent ? theme.onAccent : theme.text)
            .background(
                RoundedRectangle(cornerRadius: max(3, theme.radius * 0.55), style: .continuous)
                    .fill(prominent ? AnyShapeStyle(theme.accentGradient) : AnyShapeStyle(theme.control))
            )
            .overlay(
                RoundedRectangle(cornerRadius: max(3, theme.radius * 0.55), style: .continuous)
                    .strokeBorder(theme.stroke, lineWidth: prominent ? 0 : 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

// MARK: - Hotkey recorder

/// Macro-free replacement for `@State` (the Command Line Tools SDK ships without the SwiftUI macro plugin).
final class ViewFlag: ObservableObject {
    @Published var value = false
}

final class HotKeyRecorderModel: ObservableObject {
    @Published private(set) var recording = false
    private var monitor: Any?

    func start(onCapture: @escaping (Shortcut?) -> Void) {
        guard !recording else { return }
        recording = true
        HotKeyCenter.shared.suspend()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let mods = event.modifierFlags.intersection(Shortcut.relevantModifiers)
            if mods.isEmpty {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.stop(); return nil
                case kVK_Delete, kVK_ForwardDelete:
                    self.stop(); onCapture(nil); return nil
                default:
                    if !Shortcut.isFunctionKey(event.keyCode) { NSSound.beep(); return nil }
                }
            }
            // Stop first so the hotkey center is resumed before the new shortcut registers.
            self.stop()
            onCapture(Shortcut(event: event))
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if recording { HotKeyCenter.shared.resume() }
        recording = false
    }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
}

struct HotKeyRecorder: View {
    @Environment(\.theme) private var theme
    @Binding var shortcut: Shortcut?
    @StateObject private var model = HotKeyRecorderModel()

    var body: some View {
        let recording = model.recording
        HStack(spacing: 6) {
            Button(action: { recording ? model.stop() : model.start { shortcut = $0 } }) {
                HStack(spacing: 6) {
                    if recording || shortcut == nil {
                        Image(systemName: recording ? "record.circle" : "plus")
                            .symbolEffect(.pulse, isActive: recording)
                    }
                    Text(recording ? "Press keys…" : (shortcut?.display ?? "Record shortcut"))
                        .font(theme.font(12, .semibold).monospacedDigit())
                }
                .padding(.horizontal, 12)
                .frame(height: 28)
                .foregroundStyle(recording ? theme.accent : theme.text)
                .background(Capsule().fill(recording ? theme.accent.opacity(0.15) : theme.control))
                .overlay(Capsule().strokeBorder(recording ? theme.accent : theme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Click, then press a key combination. Esc cancels, Delete clears.")

            if shortcut != nil, !recording {
                Button { shortcut = nil } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.textMuted)
                }
                .buttonStyle(.plain)
                .help("Clear shortcut")
            }
        }
        .onDisappear { model.stop() }
    }
}

// MARK: - Window configuration

/// Reaches the hosting NSWindow to tune chrome that SwiftUI doesn't expose.
struct WindowConfigurator: NSViewRepresentable {
    let configure: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { if let w = view.window { configure(w) } }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
