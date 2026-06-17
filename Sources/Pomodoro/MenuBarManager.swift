import Foundation
import Combine
import AppKit

final class MenuBarManager: ObservableObject {
    private var statusItem: NSStatusItem!
    private var progressLayer: CALayer!
    private var trackLayer: CALayer!
    private var timeLabel: NSTextField!

    private var timerManager: TimerManager
    private var cancellables = Set<AnyCancellable>()

    init(timerManager: TimerManager) {
        self.timerManager = timerManager
        setupStatusItem()
        observeTimer()
    }

    private func setupStatusItem() {
        let barW: CGFloat = 72
        let barH: CGFloat = 18
        let totalW: CGFloat = barW + 4   // 76pt total, 2pt pad each side

        statusItem = NSStatusBar.system.statusItem(withLength: totalW)

        let height = NSStatusBar.system.thickness
        guard let button = statusItem.button else { return }

        // Container fills the button exactly
        button.wantsLayer = true
        button.frame = NSRect(x: 0, y: 0, width: totalW, height: height)

        // Track layer (background bar)
        trackLayer = CALayer()
        trackLayer.frame = NSRect(x: 2, y: (height - barH) / 2, width: barW, height: barH)
        trackLayer.cornerRadius = 4
        trackLayer.backgroundColor = NSColor.tertiaryLabelColor.withAlphaComponent(0.2).cgColor
        button.layer?.addSublayer(trackLayer)

        // Progress layer
        progressLayer = CALayer()
        progressLayer.frame = trackLayer.bounds
        progressLayer.cornerRadius = 4
        progressLayer.backgroundColor = TimerManager.focusColor.cgColor
        progressLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        progressLayer.position = CGPoint(x: trackLayer.frame.minX, y: trackLayer.frame.midY)
        button.layer?.addSublayer(progressLayer)

        // Time label centered on bar
        timeLabel = NSTextField(labelWithString: timerManager.statusBarText)
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        timeLabel.alignment = .center
        timeLabel.textColor = .labelColor
        timeLabel.backgroundColor = .clear
        timeLabel.isBezeled = false
        timeLabel.sizeToFit()
        let labelW: CGFloat = 50
        timeLabel.frame = NSRect(x: (totalW - labelW) / 2,
                                  y: (height - timeLabel.frame.height) / 2,
                                  width: labelW, height: timeLabel.frame.height)
        button.addSubview(timeLabel)

        // Click via button action (reliable)
        button.target = self
        button.action = #selector(toggleWindow)
    }

    private func observeTimer() {
        timerManager.$remainingSeconds
            .combineLatest(timerManager.$totalSeconds)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] remaining, total in
                self?.updateProgress(remaining: remaining, total: total)
            }
            .store(in: &cancellables)
    }

    private func updateProgress(remaining: Int, total: Int) {
        let fraction = total > 0 ? CGFloat(remaining) / CGFloat(total) : 0
        progressLayer.bounds = CGRect(
            x: 0, y: 0,
            width: trackLayer.bounds.width * fraction,
            height: trackLayer.bounds.height
        )
        timeLabel.stringValue = timerManager.statusBarText
    }

    @objc private func toggleWindow() {
        guard let window = NSApp.windows.first(where: { $0.title.contains("Pomodoro") })
                ?? NSApp.windows.first else { return }
        if window.isVisible {
            window.orderOut(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
    }

    func cleanup() {
        NSStatusBar.system.removeStatusItem(statusItem)
    }
}
