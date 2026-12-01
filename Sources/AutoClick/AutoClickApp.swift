import SwiftUI
import Combine

@main
enum Entry {
    static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render-icon"), i + 1 < args.count {
            do {
                try IconRenderer.exportIconset(to: args[i + 1])
                exit(0)
            } catch {
                FileHandle.standardError.write(Data("icon export failed: \(error)\n".utf8))
                exit(1)
            }
        }
        AutoClickApp.main()
    }
}

@MainActor
final class AppModel {
    static let shared = AppModel()

    let store = ConfigStore()
    let themes = ThemeStore()
    let permissions = PermissionMonitor()
    lazy var engine = ClickEngine(store: store, permissions: permissions)

    weak var mainWindow: NSWindow?
    var openMainWindow: (() -> Void)?

    func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = mainWindow {
            window.makeKeyAndOrderFront(nil)
        } else {
            openMainWindow?()
        }
    }
}

struct AutoClickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    // Only `store` is observed here (for the menu bar toggle). Observing the engine at the
    // App level would rebuild every scene — and the main menu — on each 15 Hz UI refresh.
    @ObservedObject private var store = AppModel.shared.store
    private let themes = AppModel.shared.themes
    private let engine = AppModel.shared.engine
    private let permissions = AppModel.shared.permissions

    var body: some Scene {
        Window("AutoClick", id: "main") {
            ContentView()
                .environmentObject(engine)
                .environmentObject(store)
                .environmentObject(themes)
                .environmentObject(permissions)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands { AppCommands(engine: engine, store: store, themes: themes) }

        Settings {
            SettingsView()
                .environmentObject(store)
                .environmentObject(themes)
        }

        // SwiftUI writes `isInserted` back during scene updates; a write that re-publishes
        // an unchanged value would invalidate the scene graph again and recurse forever.
        MenuBarExtra(isInserted: store.binding(\.showMenuBarIcon)) {
            MenuBarContent()
                .environmentObject(engine)
                .environmentObject(store)
                .environmentObject(themes)
        } label: {
            MenuBarLabel()
                .environmentObject(engine)
        }
    }
}

struct MenuBarLabel: View {
    @EnvironmentObject private var engine: ClickEngine

    var body: some View {
        Image(systemName: engine.phase.symbol)
    }
}

struct AppCommands: Commands {
    let engine: ClickEngine
    @ObservedObject var store: ConfigStore
    @ObservedObject var themes: ThemeStore

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}
        CommandMenu("Clicker") {
            Button("Start / Stop Clicking") { engine.toggle() }
                .keyboardShortcut(.return, modifiers: .command)
            Divider()
            Toggle("Advanced Mode", isOn: store.binding(\.advanced))
                .keyboardShortcut("e", modifiers: .command)
        }
        CommandMenu("Theme") {
            Picker("Theme", selection: themes.idBinding) {
                ForEach(Theme.all) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            Divider()
            Button("Next Theme") { themes.cycle(1) }
                .keyboardShortcut("]", modifiers: .command)
            Button("Previous Theme") { themes.cycle(-1) }
                .keyboardShortcut("[", modifiers: .command)
        }
        CommandGroup(replacing: .help) {
            Link("Original Autoclick by inket", destination: URL(string: "https://github.com/inket/Autoclick")!)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var cancellables = Set<AnyCancellable>()
    private var iconTimer: Timer?
    private var iconFrame = 0
    private var iconCache: [String: NSImage] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            let model = AppModel.shared
            NSApp.setActivationPolicy(.regular)
            model.themes.applyAppearance()

            HotKeyCenter.shared.onTrigger = { MainActor.assumeIsolated { model.engine.toggle() } }
            HotKeyCenter.shared.register(model.store.shortcut)

            Publishers.CombineLatest3(model.engine.$phase.removeDuplicates(), model.themes.$current, model.store.$animateDockIcon)
                .receive(on: RunLoop.main)
                .sink { [weak self] phase, theme, animate in
                    self?.updateDockIcon(phase: phase, theme: theme, animate: animate)
                }
                .store(in: &cancellables)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { MainActor.assumeIsolated { AppModel.shared.showMainWindow() } }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { AppModel.shared.engine.stop() }
    }

    private func updateDockIcon(phase: ClickPhase, theme: Theme, animate: Bool) {
        iconTimer?.invalidate()
        iconTimer = nil
        let effectivePhase = animate ? phase : .idle
        setIcon(IconState(effectivePhase, frame: 0), theme: theme)
        guard effectivePhase == .clicking else { return }
        iconTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.iconFrame = (self.iconFrame + 1) % 4
            self.setIcon(.clicking(frame: self.iconFrame), theme: theme)
        }
    }

    private func setIcon(_ state: IconState, theme: Theme) {
        let key = "\(theme.id)-\(state)"
        let image = iconCache[key] ?? IconRenderer.image(state: state, theme: theme)
        iconCache[key] = image
        NSApp.applicationIconImage = image
    }
}
