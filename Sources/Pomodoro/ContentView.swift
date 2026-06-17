import AppKit
import Combine

// MARK: - Arc Progress View

final class ArcProgressView: NSView {
    var progress: Double = 1.0 { didSet { needsDisplay = true } }
    var color: NSColor = TimerManager.focusColor { didSet { needsDisplay = true } }

    private let arcWidth: CGFloat = 10
    private var timeField: NSTextField!

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        timeField = NSTextField(labelWithString: "25:00")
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

        // Background arc (full top semicircle)
        let bg = CGMutablePath()
        bg.addArc(center: center, radius: radius, startAngle: .pi, endAngle: 0, clockwise: false)
        ctx.setStrokeColor(color.withAlphaComponent(0.15).cgColor)
        ctx.setLineWidth(arcWidth); ctx.setLineCap(.round)
        ctx.addPath(bg); ctx.strokePath()

        // Progress arc (fills left-to-right on top half)
        let sweep = CGFloat.pi * CGFloat(progress)
        let pg = CGMutablePath()
        pg.addArc(center: center, radius: radius, startAngle: .pi, endAngle: .pi - sweep, clockwise: false)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(arcWidth); ctx.setLineCap(.round)
        ctx.addPath(pg); ctx.strokePath()
    }

    func update(progress: Double, timeText: String) {
        self.progress = progress
        timeField.stringValue = timeText
    }
}

// MARK: - Linear Progress Bar

final class LinearProgressBar: NSView {
    var progress: Double = 1.0 { didSet { updateBar() } }
    var color: NSColor = TimerManager.focusColor { didSet { updateBar() } }
    private let track = CALayer(), bar = CALayer()
    private let barHeight: CGFloat = 6

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(track)
        layer?.addSublayer(bar)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        track.frame = bounds
        track.cornerRadius = barHeight / 2
        track.backgroundColor = color.withAlphaComponent(0.15).cgColor
        updateBar()
    }
    private func updateBar() {
        let w = max(barHeight, bounds.width * CGFloat(progress))
        bar.frame = CGRect(x: 0, y: 0, width: w, height: bounds.height)
        bar.cornerRadius = barHeight / 2
        bar.backgroundColor = color.cgColor
    }
}

// MARK: - Content View

final class ContentView: NSView {
    private let timerManager: TimerManager
    private var bag = Set<AnyCancellable>()

    private let arcView = ArcProgressView(frame: .zero)
    private let linearBar = LinearProgressBar(frame: .zero)
    private var presetButtons: [NSButton] = []
    private let customBtn: NSButton
    private let startBtn: NSButton
    private let resetBtn: NSButton

    // custom duration sheet
    private var customPanel: NSPanel?
    private var hourStepper: NSStepper!, minStepper: NSStepper!
    private var hourField: NSTextField!, minField: NSTextField!

    init(timerManager: TimerManager) {
        self.timerManager = timerManager

        startBtn = NSButton(title: "▶  开始", target: nil, action: nil)
        startBtn.bezelStyle = .regularSquare; startBtn.isBordered = false; startBtn.wantsLayer = true

        resetBtn = NSButton(title: "↺  重置", target: nil, action: nil)
        resetBtn.bezelStyle = .regularSquare; resetBtn.isBordered = false; resetBtn.wantsLayer = true

        customBtn = NSButton(image: NSImage(systemSymbolName: "gearshape", accessibilityDescription: "自定义")!,
                             target: nil, action: nil)
        customBtn.bezelStyle = .regularSquare; customBtn.isBordered = false

        super.init(frame: .zero)
        wantsLayer = true
        addSubview(arcView)
        addSubview(linearBar)
        for (t, m) in [("15m",15), ("30m",30), ("45m",45), ("60m",60)] {
            let b = NSButton(title: t, target: nil, action: nil)
            b.bezelStyle = .regularSquare; b.isBordered = false; b.wantsLayer = true; b.tag = m
            presetButtons.append(b); addSubview(b)
        }
        addSubview(customBtn)
        addSubview(startBtn)
        addSubview(resetBtn)
        wireActions()
        wireObservers()
        updateUI()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Layout

    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); layoutSubviews() }
    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        frame = NSRect(x: 0, y: 0, width: 360, height: 400)
        layoutSubviews()
    }

    private func layoutSubviews() {
        let w = bounds.width, pad: CGFloat = 24
        let titleGap: CGFloat = 36

        // Arc — centered below title bar
        arcView.frame = NSRect(x: (w - 230)/2, y: 130 - titleGap, width: 230, height: 140)

        // Linear bar
        linearBar.frame = NSRect(x: pad + 20, y: 100 - titleGap, width: w - (pad + 20)*2, height: 6)

        // Preset buttons
        let bw: CGFloat = 58, bh: CGFloat = 28, gap: CGFloat = 6
        let totalW = CGFloat(presetButtons.count)*bw + CGFloat(presetButtons.count-1)*gap + 32
        var x = (w - totalW)/2
        for b in presetButtons {
            b.frame = NSRect(x: x, y: 58 - titleGap, width: bw, height: bh)
            x += bw + gap
        }
        customBtn.frame = NSRect(x: x + 4, y: 58 - titleGap, width: 28, height: 28)

        // Control buttons
        startBtn.frame  = NSRect(x: (w - 250)/2, y: 14, width: 120, height: 38)
        resetBtn.frame  = NSRect(x: startBtn.frame.maxX + 16, y: 19, width: 100, height: 28)
    }

    // MARK: Actions

    private func wireActions() {
        for b in presetButtons { b.target = self; b.action = #selector(presetHit) }
        customBtn.target = self; customBtn.action = #selector(showCustom)
        startBtn.target = self; startBtn.action = #selector(toggleTimer)
        resetBtn.target = self; resetBtn.action = #selector(doReset)
    }

    @objc private func presetHit(_ sender: NSButton) {
        guard !timerManager.isRunning else { return }
        timerManager.setDuration(minutes: sender.tag)
    }
    @objc private func toggleTimer() { timerManager.isRunning ? timerManager.pause() : timerManager.start() }
    @objc private func doReset() { timerManager.reset() }

    // MARK: Custom duration

    @objc private func showCustom() {
        if customPanel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 280, height: 190),
                            styleMask: [.titled, .closable], backing: .buffered, defer: false)
            p.title = "自定义时长"; p.isReleasedWhenClosed = false
            let c = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 190))

            let hl = NSTextField(labelWithString: "小时"); hl.frame = NSRect(x: 36, y: 115, width: 36, height: 16); c.addSubview(hl)
            hourStepper = NSStepper(frame: NSRect(x: 28, y: 80, width: 20, height: 28)); hourStepper.maxValue = 3
            hourStepper.target = self; hourStepper.action = #selector(stepChanged); c.addSubview(hourStepper)
            hourField = NSTextField(frame: NSRect(x: 56, y: 83, width: 30, height: 24)); hourField.isEditable = true
            hourField.stringValue = "0"; hourField.alignment = .center; c.addSubview(hourField)

            let ml = NSTextField(labelWithString: "分钟"); ml.frame = NSRect(x: 140, y: 115, width: 36, height: 16); c.addSubview(ml)
            minStepper = NSStepper(frame: NSRect(x: 138, y: 80, width: 20, height: 28)); minStepper.maxValue = 59
            minStepper.increment = 5; minStepper.integerValue = 25
            minStepper.target = self; minStepper.action = #selector(stepChanged); c.addSubview(minStepper)
            minField = NSTextField(frame: NSRect(x: 163, y: 83, width: 30, height: 24)); minField.isEditable = true
            minField.stringValue = "25"; minField.alignment = .center; c.addSubview(minField)

            let sum = NSTextField(labelWithString: "共 25 分钟"); sum.frame = NSRect(x: 0, y: 50, width: 280, height: 16)
            sum.alignment = .center; sum.textColor = .secondaryLabelColor
            sum.identifier = NSUserInterfaceItemIdentifier("sum"); c.addSubview(sum)

            let cancel = NSButton(title: "取消", target: self, action: #selector(closeCustom))
            cancel.frame = NSRect(x: 68, y: 10, width: 80, height: 28); c.addSubview(cancel)
            let set = NSButton(title: "设置", target: self, action: #selector(applyCustom))
            set.frame = NSRect(x: 152, y: 10, width: 80, height: 28); set.keyEquivalent = "\r"; c.addSubview(set)

            p.contentView = c; customPanel = p
        }
        if let w = window {
            let pf = customPanel!.frame
            customPanel!.setFrameOrigin(NSPoint(x: w.frame.midX - pf.width/2, y: w.frame.midY - pf.height/2))
            w.addChildWindow(customPanel!, ordered: .above)
        }
        customPanel?.makeKeyAndOrderFront(nil)
    }

    @objc private func stepChanged() {
        hourField.stringValue = "\(hourStepper.integerValue)"
        minField.stringValue = "\(minStepper.integerValue)"
        let t = hourStepper.integerValue * 60 + minStepper.integerValue
        for v in customPanel?.contentView?.subviews ?? [] {
            if let f = v as? NSTextField, f.identifier?.rawValue == "sum" { f.stringValue = "共 \(t) 分钟" }
        }
    }

    @objc private func closeCustom() {
        if let w = window, let p = customPanel { w.removeChildWindow(p); p.close() }
    }
    @objc private func applyCustom() {
        let t = max(1, hourStepper.integerValue * 60 + minStepper.integerValue)
        timerManager.setDuration(minutes: t); closeCustom()
    }

    // MARK: Observe

    private func wireObservers() {
        timerManager.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateUI() }
            .store(in: &bag)
    }

    // MARK: UI update

    private func updateUI() {
        let tm = timerManager
        let c = TimerManager.focusColor

        arcView.update(progress: tm.progress, timeText: tm.displayTime)
        arcView.color = c
        linearBar.progress = tm.progress; linearBar.color = c

        // Start button
        let title = tm.isRunning ? "⏸  暂停" : "▶  开始"
        startBtn.layer?.cornerRadius = startBtn.frame.height / 2
        startBtn.layer?.backgroundColor = c.cgColor
        startBtn.attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 14, weight: .semibold)
        ])

        // Reset
        resetBtn.isEnabled = !(tm.remainingSeconds == tm.totalSeconds && !tm.isRunning)

        // Preset highlights
        for b in presetButtons {
            let sel = tm.totalSeconds == b.tag * 60 && !tm.isRunning && !tm.isFinished
            stylePreset(b, sel: sel)
        }
    }

    private func stylePreset(_ b: NSButton, sel: Bool) {
        b.layer?.cornerRadius = b.frame.height / 2
        b.layer?.backgroundColor = sel ? NSColor.controlAccentColor.cgColor : NSColor.quaternaryLabelColor.cgColor
        b.attributedTitle = NSAttributedString(string: b.title, attributes: [
            .foregroundColor: sel ? NSColor.white : NSColor.labelColor,
            .font: NSFont.systemFont(ofSize: 12, weight: sel ? .semibold : .regular)
        ])
    }
}
