import Foundation
import QuartzCore

enum PauseReason: Equatable {
    case fnKey, mouseMoving, overApp

    var description: String {
        switch self {
        case .fnKey: "fn held"
        case .mouseMoving: "mouse moving"
        case .overApp: "cursor over AutoClick"
        }
    }
}

enum ClickPhase: Equatable {
    case idle, waiting, clicking, paused(PauseReason)

    var isRunning: Bool { self != .idle }

    var symbol: String {
        switch self {
        case .idle: "cursorarrow.click"
        case .waiting: "timer"
        case .clicking: "cursorarrow.click.2"
        case .paused: "pause.circle"
        }
    }
}

enum StopReason: Equatable {
    case user, clickLimit(Int), timeLimit
}

/// Runs the click loop on a dedicated high-priority queue so the UI never throttles the click rate.
/// All mutable timer state is confined to `queue`; the snapshot is shared with the main thread under `lock`.
final class ClickWorker: @unchecked Sendable {
    struct Snapshot {
        var phase: ClickPhase = .idle
        var clicks = 0
        var waitUntil: Date?
        var clickingSince: Date?
    }

    var onFinish: ((StopReason) -> Void)?

    private let queue = DispatchQueue(label: "dev.autoclick.worker", qos: .userInteractive)
    private let lock = NSLock()
    private var shared = Snapshot()
    private var exclusionRect: CGRect = .null

    // queue-confined
    private var plan: RunPlan?
    private var clickTimer: DispatchSourceTimer?
    private var sensorTimer: DispatchSourceTimer?
    private var startTimer: DispatchSourceTimer?
    private var stopTimer: DispatchSourceTimer?
    private var lastLocation = CGPoint(x: -1, y: -1)
    private var lastMoved: CFTimeInterval = -.greatestFiniteMagnitude
    private var fnDown = false
    private var isClicking = false

    func snapshot() -> Snapshot { lock.withLock { shared } }

    /// Region (CG global coordinates) where clicks are suppressed — the app's own key window.
    func setExclusionRect(_ rect: CGRect) { lock.withLock { exclusionRect = rect } }

    func start(_ plan: RunPlan) {
        queue.async { [self] in
            cancelTimers()
            self.plan = plan
            isClicking = false
            lastLocation = MouseClicker.cursorLocation()
            lastMoved = -.greatestFiniteMagnitude
            fnDown = MouseClicker.isFnDown()
            lock.withLock { shared = Snapshot() }

            sensorTimer = makeTimer(interval: 0.03, leeway: .milliseconds(5)) { [weak self] in self?.sense() }

            if plan.startDelay > 0 {
                lock.withLock {
                    shared.phase = .waiting
                    shared.waitUntil = Date().addingTimeInterval(plan.startDelay)
                }
                startTimer = makeOneShot(after: plan.startDelay) { [weak self] in self?.beginClicking() }
            } else {
                beginClicking()
            }
        }
    }

    func stop() {
        queue.async { [self] in finish(.user) }
    }

    // MARK: - Queue-confined

    private func beginClicking() {
        guard let plan else { return }
        startTimer?.cancel(); startTimer = nil
        isClicking = true
        lock.withLock {
            shared.waitUntil = nil
            shared.clickingSince = Date()
        }
        updatePhase(at: MouseClicker.cursorLocation())

        if let seconds = plan.stopAfterSeconds {
            stopTimer = makeOneShot(after: seconds) { [weak self] in self?.finish(.timeLimit) }
        }
        let leeway: DispatchTimeInterval = plan.interval < 0.05 ? .microseconds(200) : .milliseconds(2)
        clickTimer = makeTimer(interval: plan.interval, leeway: leeway) { [weak self] in self?.tick() }
    }

    private func sense() {
        let location = MouseClicker.cursorLocation()
        track(location)
        fnDown = MouseClicker.isFnDown()
        if isClicking { updatePhase(at: location) }
    }

    private func track(_ location: CGPoint) {
        if location != lastLocation {
            lastLocation = location
            lastMoved = CACurrentMediaTime()
        }
    }

    private func pauseReason(at location: CGPoint) -> PauseReason? {
        if fnDown { return .fnKey }
        if let still = plan?.stationarySeconds, CACurrentMediaTime() - lastMoved < still { return .mouseMoving }
        if lock.withLock({ exclusionRect }).contains(location) { return .overApp }
        return nil
    }

    @discardableResult
    private func updatePhase(at location: CGPoint) -> PauseReason? {
        let reason = pauseReason(at: location)
        let phase: ClickPhase = reason.map { .paused($0) } ?? .clicking
        lock.withLock { if shared.phase != phase { shared.phase = phase } }
        return reason
    }

    private func tick() {
        guard let plan, isClicking else { return }
        let location = MouseClicker.cursorLocation()
        track(location)
        if updatePhase(at: location) != nil { return }

        MouseClicker.click(plan.button, kind: plan.kind, at: location)
        let count = lock.withLock { () -> Int in
            shared.clicks += 1
            return shared.clicks
        }
        if let limit = plan.stopAfterClicks, count >= limit {
            finish(.clickLimit(count))
        }
    }

    private func finish(_ reason: StopReason) {
        guard plan != nil else { return }
        cancelTimers()
        plan = nil
        isClicking = false
        lock.withLock {
            shared.phase = .idle
            shared.waitUntil = nil
        }
        let callback = onFinish
        DispatchQueue.main.async { callback?(reason) }
    }

    private func cancelTimers() {
        [clickTimer, sensorTimer, startTimer, stopTimer].forEach { $0?.cancel() }
        clickTimer = nil; sensorTimer = nil; startTimer = nil; stopTimer = nil
    }

    private func makeTimer(interval: Double, leeway: DispatchTimeInterval, handler: @escaping () -> Void) -> DispatchSourceTimer {
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        let nanos = max(1, Int(interval * 1_000_000_000))
        timer.schedule(deadline: .now() + .nanoseconds(nanos), repeating: .nanoseconds(nanos), leeway: leeway)
        timer.setEventHandler(handler: handler)
        timer.resume()
        return timer
    }

    private func makeOneShot(after seconds: Double, handler: @escaping () -> Void) -> DispatchSourceTimer {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + seconds, leeway: .milliseconds(5))
        timer.setEventHandler(handler: handler)
        timer.resume()
        return timer
    }
}
