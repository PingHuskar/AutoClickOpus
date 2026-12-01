import AppKit
import Combine

/// Main-thread facade over `ClickWorker` that publishes throttled UI state.
@MainActor
final class ClickEngine: ObservableObject {
    @Published private(set) var phase: ClickPhase = .idle
    @Published private(set) var clicks = 0
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var clicksPerSecond: Double = 0
    /// 0...1 progress for the ring (countdown while waiting, limit progress while clicking).
    @Published private(set) var progress: Double = 0
    @Published private(set) var hasLimit = false
    @Published private(set) var countdown: Int?
    @Published private(set) var message = "Ready"

    var isRunning: Bool { phase.isRunning }

    private let worker = ClickWorker()
    private let store: ConfigStore
    private let permissions: PermissionMonitor
    private var plan: RunPlan?
    private var uiTimer: Timer?
    private var samples: [(time: CFTimeInterval, clicks: Int)] = []

    init(store: ConfigStore, permissions: PermissionMonitor) {
        self.store = store
        self.permissions = permissions
        worker.onFinish = { [weak self] reason in
            MainActor.assumeIsolated { self?.didFinish(reason) }
        }
    }

    func toggle() {
        isRunning ? stop() : start()
    }

    func start() {
        guard !isRunning else { return }
        permissions.refresh()
        guard permissions.isTrusted else {
            // Don't start without permission: the user would be clicking inside System Settings.
            permissions.request()
            message = "Accessibility access needed"
            return
        }

        let plan = RunPlan(config: store.config, advanced: store.advanced)
        self.plan = plan
        hasLimit = plan.stopAfterClicks != nil || plan.stopAfterSeconds != nil
        clicks = 0
        elapsed = 0
        clicksPerSecond = 0
        progress = 0
        samples = []
        updateExclusion()
        worker.start(plan)
        phase = plan.startDelay > 0 ? .waiting : .clicking

        uiTimer?.invalidate()
        uiTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 15.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        RunLoop.main.add(uiTimer!, forMode: .common)
    }

    func stop() {
        guard isRunning else { return }
        worker.stop()
    }

    private func didFinish(_ reason: StopReason) {
        refresh()
        uiTimer?.invalidate()
        uiTimer = nil
        phase = .idle
        countdown = nil
        clicksPerSecond = 0
        switch reason {
        case .user:
            message = clicks > 0 ? "Stopped after \(clicks.formatted()) clicks" : "Stopped"
        case .clickLimit(let n):
            progress = 1
            message = "Done — \(n.formatted()) clicks"
        case .timeLimit:
            progress = 1
            message = "Done — time limit reached"
        }
        plan = nil
    }

    private func refresh() {
        updateExclusion()
        let snap = worker.snapshot()
        let now = Date()

        if snap.phase != .idle, snap.phase != phase { phase = snap.phase }
        if snap.clicks != clicks { clicks = snap.clicks }

        if let since = snap.clickingSince {
            elapsed = now.timeIntervalSince(since)
        }

        // Rolling one-second click rate.
        let t = CACurrentMediaTime()
        samples.append((t, snap.clicks))
        samples.removeAll { t - $0.time > 1.0 }
        if let first = samples.first, t - first.time > 0.2 {
            clicksPerSecond = Double(snap.clicks - first.clicks) / (t - first.time)
        }

        guard let plan else { return }
        if let until = snap.waitUntil {
            let remaining = max(0, until.timeIntervalSince(now))
            countdown = Int(remaining.rounded(.up))
            progress = plan.startDelay > 0 ? 1 - remaining / plan.startDelay : 0
        } else {
            countdown = nil
            if let limit = plan.stopAfterClicks {
                progress = min(1, Double(snap.clicks) / Double(limit))
            } else if let limit = plan.stopAfterSeconds {
                progress = min(1, elapsed / limit)
            } else {
                progress = 1
            }
        }
    }

    /// Suppress clicks while the cursor is over AutoClick's own focused window (as the original app did).
    private func updateExclusion() {
        guard NSApp.isActive, let window = NSApp.keyWindow, window.isVisible,
              let primary = NSScreen.screens.first else {
            worker.setExclusionRect(.null)
            return
        }
        let f = window.frame
        let cgRect = CGRect(x: f.minX, y: primary.frame.height - f.maxY, width: f.width, height: f.height)
        worker.setExclusionRect(cgRect)
    }
}
