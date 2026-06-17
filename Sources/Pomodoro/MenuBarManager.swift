import Foundation
import Combine
import AppKit

final class MenuBarManager: ObservableObject {
    private var statusItem: NSStatusItem!
    private var progressLayer: CALayer!
    private var trackLayer: CALayer!
    private var timeLabel: NSTextField!
    private var containerView: NSView!

    private var timerManager: TimerManager
    private var cancellables = Set<AnyCancellable>()

    init(timerManager: TimerManager) {
        self.timerManager = timerManager
        setupStatusItem()
        observeTimer()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: 130)
        statusItem.autosaveName = "PomodoroMenuBar"

        let height = NSStatusBar.system.thickness
        containerView = NSView(frame: NSRect(x: 0, y: 0, width: 126, height: height))
        containerView.wantsLayer = true

        // Track (background)
        trackLayer = CALayer()
        trackLayer.frame = NSRect(x: 2, y: (height - 18) / 2, width: 90, height: 18)
        trackLayer.cornerRadius = 4
        trackLayer.backgroundColor = NSColor.tertiaryLabelColor.withAlphaComponent(0.2).cgColor
        containerView.layer?.addSublayer(trackLayer)

        // Progress (color fill, depletes right-to-left via bounds change)
        progressLayer = CALayer()
        progressLayer.frame = trackLayer.bounds
        progressLayer.cornerRadius = 4
        progressLayer.backgroundColor = timerManager.mode.nsColor.cgColor
        progressLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        progressLayer.position = CGPoint(x: trackLayer.frame.minX, y: trackLayer.frame.midY)
        containerView.layer?.addSublayer(progressLayer)

        // Time label centered on top of bar
        timeLabel = NSTextField(labelWithString: timerManager.statusBarText)
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        timeLabel.alignment = .center
        timeLabel.textColor = .labelColor
        timeLabel.backgroundColor = .clear
        timeLabel.isBezeled = false
        timeLabel.sizeToFit()
        let labelWidth: CGFloat = 50
        timeLabel.frame = NSRect(
            x: trackLayer.frame.midX - labelWidth / 2,
            y: trackLayer.frame.midY - timeLabel.frame.height / 2,
            width: labelWidth,
            height: timeLabel.frame.height
        )
        containerView.addSubview(timeLabel)

        // Click gesture to toggle window
        let clickGesture = NSClickGestureRecognizer(target: self, action: #selector(statusItemClicked))
        containerView.addGestureRecognizer(clickGesture)

        statusItem.button?.addSubview(containerView)
        statusItem.button?.frame = containerView.frame
    }

    private func observeTimer() {
        timerManager.$remainingSeconds
            .combineLatest(timerManager.$totalSeconds, timerManager.$mode)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] remaining, total, mode in
                self?.updateProgress(remaining: remaining, total: total, mode: mode)
            }
            .store(in: &cancellables)
    }

    private func updateProgress(remaining: Int, total: Int, mode: PomodoroMode) {
        let fraction = total > 0 ? CGFloat(remaining) / CGFloat(total) : 0
        let fullWidth = trackLayer.bounds.width

        // Deplete right-to-left: progress bar bounds shrink from right side
        progressLayer.bounds = CGRect(
            x: 0, y: 0,
            width: fullWidth * fraction,
            height: trackLayer.bounds.height
        )
        progressLayer.backgroundColor = mode.nsColor.cgColor
        timeLabel.stringValue = timerManager.statusBarText
    }

    @objc private func statusItemClicked() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.isVisible || $0.title.contains("Pomodoro") }) {
            window.makeKeyAndOrderFront(nil)
        } else if let window = NSApp.windows.first {
            window.makeKeyAndOrderFront(nil)
        }
    }

    func cleanup() {
        NSStatusBar.system.removeStatusItem(statusItem)
    }
}
