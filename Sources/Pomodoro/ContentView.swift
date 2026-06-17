import AppKit
import Combine

// MARK: - Arc Progress View

final class ArcProgressView: NSView {
    var progress: Double = 1.0 { didSet { needsDisplay = true } }
    var color: NSColor = .systemRed { didSet { needsDisplay = true } }
    var timeText: String = "25:00"

    private let arcWidth: CGFloat = 10
    private var timeField: NSTextField!

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        timeField = NSTextField(labelWithString: timeText)
        timeField.font = NSFont.monospacedDigitSystemFont(ofSize: 48, weight: .light)
        timeField.alignment = .center
        timeField.textColor = .labelColor
        timeField.backgroundColor = .clear
        timeField.isBezeled = false
        addSubview(timeField)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        timeField.frame = bounds
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        let center = CGPoint(x: bounds.midX, y: bounds.maxY - 12)
        let radius = min(bounds.width / 2, bounds.height) - arcWidth
        let startAngle: CGFloat = .pi
        let endAngle: CGFloat = 0

        // Background arc
        let bgPath = CGMutablePath()
        bgPath.addArc(center: center, radius: radius,
                      startAngle: startAngle, endAngle: endAngle, clockwise: false)
        ctx.setStrokeColor(color.withAlphaComponent(0.15).cgColor)
        ctx.setLineWidth(arcWidth)
        ctx.setLineCap(.round)
        ctx.addPath(bgPath)
        ctx.strokePath()

        // Progress arc
        let progressPath = CGMutablePath()
        let sweepAngle = CGFloat.pi * CGFloat(progress)
        progressPath.addArc(center: center, radius: radius,
                            startAngle: startAngle, endAngle: startAngle - sweepAngle,
                            clockwise: false)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(arcWidth)
        ctx.setLineCap(.round)
        ctx.addPath(progressPath)
        ctx.strokePath()
    }

    func update(progress: Double, color: NSColor, timeText: String) {
        self.progress = progress
        self.color = color
        self.timeText = timeText
        timeField.stringValue = timeText
    }
}

// MARK: - Linear Progress Bar

final class LinearProgressBar: NSView {
    var progress: Double = 1.0 { didSet { updateBar() } }
    var color: NSColor = .systemRed { didSet { updateBar() } }

    private let trackLayer = CALayer()
    private let barLayer = CALayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(trackLayer)
        layer?.addSublayer(barLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        trackLayer.frame = bounds
        trackLayer.cornerRadius = bounds.height / 2
        trackLayer.backgroundColor = color.withAlphaComponent(0.15).cgColor
        updateBar()
    }

    private func updateBar() {
        let w = max(bounds.height, bounds.width * CGFloat(progress))
        barLayer.frame = CGRect(x: 0, y: 0, width: w, height: bounds.height)
        barLayer.cornerRadius = bounds.height / 2
        barLayer.backgroundColor = color.cgColor
    }

    func update(progress: Double, color: NSColor) {
        self.progress = progress
        self.color = color
    }
}

// MARK: - Main Content View

final class ContentView: NSView {
    private let timerManager: TimerManager
    private var cancellables = Set<AnyCancellable>()

    private let modeSegmented: NSSegmentedControl
    private let arcView: ArcProgressView
    private let linearBar: LinearProgressBar
    private var presetButtons: [NSButton] = []
    private let customButton: NSButton
    private let startPauseButton: NSButton
    private let resetButton: NSButton

    private var customPanel: NSPanel?
    private var customHoursField: NSTextField!
    private var customMinutesField: NSTextField!
    private var customHoursStepper: NSStepper!
    private var customMinutesStepper: NSStepper!

    init(timerManager: TimerManager) {
        self.timerManager = timerManager

        modeSegmented = NSSegmentedControl(labels: ["专注", "休息", "自定义"],
                                            trackingMode: .selectOne,
                                            target: nil, action: nil)
        modeSegmented.selectedSegment = 0

        arcView = ArcProgressView(frame: .zero)
        linearBar = LinearProgressBar(frame: .zero)

        startPauseButton = NSButton(title: "▶  开始", target: nil, action: nil)
        startPauseButton.bezelStyle = .regularSquare
        startPauseButton.isBordered = false
        startPauseButton.wantsLayer = true

        resetButton = NSButton(title: "↺  重置", target: nil, action: nil)
        resetButton.bezelStyle = .regularSquare
        resetButton.isBordered = false
        resetButton.wantsLayer = true

        customButton = NSButton(image: NSImage(systemSymbolName: "gearshape", accessibilityDescription: "自定义")!,
                                 target: nil, action: nil)
        customButton.bezelStyle = .regularSquare
        customButton.isBordered = false

        super.init(frame: .zero)
        wantsLayer = true

        addSubview(modeSegmented)
        addSubview(arcView)
        addSubview(linearBar)

        for (title, minutes) in [("15m", 15), ("30m", 30), ("45m", 45), ("60m", 60)] {
            let btn = NSButton(title: title, target: nil, action: nil)
            btn.bezelStyle = .regularSquare
            btn.isBordered = false
            btn.wantsLayer = true
            btn.tag = minutes
            presetButtons.append(btn)
            addSubview(btn)
        }
        addSubview(customButton)
        addSubview(startPauseButton)
        addSubview(resetButton)

        setupActions()
        setupObservers()
        updateUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: - Layout

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        layoutSubviews()
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        frame = NSRect(x: 0, y: 0, width: 360, height: 440)
        layoutSubviews()
    }

    private func layoutSubviews() {
        let w = bounds.width
        let pad: CGFloat = 20
        let topOffset: CGFloat = 36   // shift down to clear traffic-light buttons + title

        modeSegmented.frame = NSRect(x: pad, y: bounds.height - 40 - topOffset, width: w - pad * 2, height: 28)
        arcView.frame = NSRect(x: (w - 230) / 2, y: 140 - topOffset, width: 230, height: 140)
        linearBar.frame = NSRect(x: pad + 20, y: 110 - topOffset, width: w - (pad + 20) * 2, height: 6)

        let btnW: CGFloat = 60
        let btnH: CGFloat = 28
        let totalBtnW = CGFloat(presetButtons.count) * btnW + CGFloat(presetButtons.count - 1) * 6 + 36
        var x = (w - totalBtnW) / 2

        for btn in presetButtons {
            btn.frame = NSRect(x: x, y: 68 - topOffset, width: btnW, height: btnH)
            x += btnW + 6
        }
        customButton.frame = NSRect(x: x + 4, y: 68 - topOffset, width: 28, height: 28)

        startPauseButton.frame = NSRect(x: (w - 260) / 2, y: 20, width: 130, height: 38)
        resetButton.frame = NSRect(x: startPauseButton.frame.maxX + 20, y: 24, width: 100, height: 28)
    }

    // MARK: - Actions

    private func setupActions() {
        modeSegmented.target = self
        modeSegmented.action = #selector(modeChanged)

        for btn in presetButtons {
            btn.target = self
            btn.action = #selector(presetClicked(_:))
        }

        customButton.target = self
        customButton.action = #selector(showCustomPanel)

        startPauseButton.target = self
        startPauseButton.action = #selector(toggleTimer)

        resetButton.target = self
        resetButton.action = #selector(resetTimer)
    }

    @objc private func modeChanged() {
        let modes: [PomodoroMode] = [.focus, .break, .custom]
        guard modeSegmented.selectedSegment < modes.count else { return }
        timerManager.setMode(modes[modeSegmented.selectedSegment])
    }

    @objc private func presetClicked(_ sender: NSButton) {
        guard !timerManager.isRunning else { return }
        timerManager.pause()
        timerManager.setDuration(minutes: sender.tag)
    }

    @objc private func toggleTimer() {
        timerManager.isRunning ? timerManager.pause() : timerManager.start()
    }

    @objc private func resetTimer() {
        timerManager.reset()
    }

    // MARK: - Custom Duration Panel

    @objc private func showCustomPanel() {
        if customPanel == nil {
            let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 280, height: 200),
                                styleMask: [.titled, .closable],
                                backing: .buffered, defer: false)
            panel.title = "自定义时长"
            panel.isReleasedWhenClosed = false

            let content = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 200))

            let hLabel = NSTextField(labelWithString: "小时")
            hLabel.frame = NSRect(x: 40, y: 120, width: 40, height: 16)
            content.addSubview(hLabel)

            customHoursStepper = NSStepper(frame: NSRect(x: 30, y: 85, width: 20, height: 28))
            customHoursStepper.minValue = 0; customHoursStepper.maxValue = 2
            customHoursStepper.target = self
            customHoursStepper.action = #selector(stepperChanged)
            content.addSubview(customHoursStepper)

            customHoursField = NSTextField(frame: NSRect(x: 60, y: 88, width: 30, height: 24))
            customHoursField.isEditable = true
            customHoursField.stringValue = "0"
            customHoursField.alignment = .center
            content.addSubview(customHoursField)

            let mLabel = NSTextField(labelWithString: "分钟")
            mLabel.frame = NSRect(x: 140, y: 120, width: 40, height: 16)
            content.addSubview(mLabel)

            customMinutesStepper = NSStepper(frame: NSRect(x: 140, y: 85, width: 20, height: 28))
            customMinutesStepper.minValue = 0; customMinutesStepper.maxValue = 59
            customMinutesStepper.increment = 5
            customMinutesStepper.integerValue = 25
            customMinutesStepper.target = self
            customMinutesStepper.action = #selector(stepperChanged)
            content.addSubview(customMinutesStepper)

            customMinutesField = NSTextField(frame: NSRect(x: 165, y: 88, width: 30, height: 24))
            customMinutesField.isEditable = true
            customMinutesField.stringValue = "25"
            customMinutesField.alignment = .center
            content.addSubview(customMinutesField)

            let summary = NSTextField(labelWithString: "共 25 分钟")
            summary.frame = NSRect(x: 0, y: 55, width: 280, height: 16)
            summary.alignment = .center
            summary.textColor = .secondaryLabelColor
            summary.identifier = NSUserInterfaceItemIdentifier("summary")
            content.addSubview(summary)

            let cancelBtn = NSButton(title: "取消", target: self, action: #selector(closeCustomPanel))
            cancelBtn.frame = NSRect(x: 70, y: 12, width: 80, height: 28)
            content.addSubview(cancelBtn)

            let setBtn = NSButton(title: "设置", target: self, action: #selector(applyCustomDuration))
            setBtn.frame = NSRect(x: 155, y: 12, width: 80, height: 28)
            setBtn.keyEquivalent = "\r"
            content.addSubview(setBtn)

            panel.contentView = content
            customPanel = panel
        }

        if let window = self.window {
            let panelFrame = customPanel!.frame
            let parentFrame = window.frame
            customPanel!.setFrameOrigin(NSPoint(
                x: parentFrame.midX - panelFrame.width / 2,
                y: parentFrame.midY - panelFrame.height / 2
            ))
            window.addChildWindow(customPanel!, ordered: .above)
        }
        customPanel?.makeKeyAndOrderFront(nil)
    }

    @objc private func stepperChanged() {
        customHoursField.stringValue = "\(customHoursStepper.integerValue)"
        customMinutesField.stringValue = "\(customMinutesStepper.integerValue)"
        let total = customHoursStepper.integerValue * 60 + customMinutesStepper.integerValue
        updateSummary(total)
    }

    private func updateSummary(_ total: Int) {
        guard let content = customPanel?.contentView else { return }
        for v in content.subviews {
            if let tf = v as? NSTextField, tf.identifier?.rawValue == "summary" {
                tf.stringValue = "共 \(total) 分钟"
                return
            }
        }
    }

    @objc private func closeCustomPanel() {
        if let window = self.window, let panel = customPanel {
            window.removeChildWindow(panel)
            panel.close()
        }
    }

    @objc private func applyCustomDuration() {
        let total = max(1, customHoursStepper.integerValue * 60 + customMinutesStepper.integerValue)
        timerManager.setDuration(minutes: total)
        closeCustomPanel()
    }

    // MARK: - Observers

    private func setupObservers() {
        timerManager.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateUI()
            }
            .store(in: &cancellables)
    }

    // MARK: - UI Updates

    private func updateUI() {
        let m = timerManager
        arcView.update(progress: m.progress, color: m.mode.nsColor, timeText: m.displayTime)
        linearBar.update(progress: m.progress, color: m.mode.nsColor)

        updateButton(startPauseButton,
                     title: m.isRunning ? "⏸  暂停" : "▶  开始",
                     color: m.mode.nsColor)

        let atStart = m.remainingSeconds == m.totalSeconds && !m.isRunning
        resetButton.isEnabled = !atStart

        let modes: [PomodoroMode] = [.focus, .break, .custom]
        if let idx = modes.firstIndex(of: m.mode), modeSegmented.selectedSegment != idx {
            modeSegmented.selectedSegment = idx
        }

        updatePresetHighlights()
    }

    private func updatePresetHighlights() {
        let tm = timerManager
        for btn in presetButtons {
            let isSelected = tm.totalSeconds == btn.tag * 60 && !tm.isRunning && !tm.isFinished
            stylePresetButton(btn, isSelected: isSelected)
        }
    }

    private func updateButton(_ button: NSButton, title: String, color: NSColor) {
        button.layer?.cornerRadius = button.frame.height / 2
        button.layer?.backgroundColor = color.cgColor
        button.attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .foregroundColor: NSColor.white,
                .font: NSFont.systemFont(ofSize: 14, weight: .semibold)
            ]
        )
    }

    private func stylePresetButton(_ button: NSButton, isSelected: Bool) {
        button.layer?.cornerRadius = button.frame.height / 2
        if isSelected {
            button.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
            button.attributedTitle = NSAttributedString(
                string: button.title,
                attributes: [
                    .foregroundColor: NSColor.white,
                    .font: NSFont.systemFont(ofSize: 12, weight: .semibold)
                ]
            )
        } else {
            button.layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
            button.attributedTitle = NSAttributedString(
                string: button.title,
                attributes: [
                    .foregroundColor: NSColor.labelColor,
                    .font: NSFont.systemFont(ofSize: 12, weight: .regular)
                ]
            )
        }
    }
}
