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

        let bg = CGMutablePath()
        bg.addArc(center: center, radius: radius, startAngle: .pi, endAngle: 0, clockwise: false)
        ctx.setStrokeColor(color.withAlphaComponent(0.15).cgColor)
        ctx.setLineWidth(arcWidth); ctx.setLineCap(.round)
        ctx.addPath(bg); ctx.strokePath()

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
        track.cornerRadius = 3
        track.backgroundColor = color.withAlphaComponent(0.15).cgColor
        updateBar()
    }
    private func updateBar() {
        let w = max(6, bounds.width * CGFloat(progress))
        bar.frame = CGRect(x: 0, y: 0, width: w, height: bounds.height)
        bar.cornerRadius = 3
        bar.backgroundColor = color.cgColor
    }
}

// MARK: - Content View

final class ContentView: NSView {
    private let tm: TimerManager
    private var bag = Set<AnyCancellable>()

    private let arcView = ArcProgressView(frame: .zero)
    private let linearBar = LinearProgressBar(frame: .zero)
    private var presetButtons: [NSButton] = []
    private let customBtn: NSButton
    private let startBtn: NSButton
    private let resetBtn: NSButton

    // custom duration
    private var customPanel: NSPanel?
    private var hourStep: NSStepper!, minStep: NSStepper!
    private var hourFld: NSTextField!, minFld: NSTextField!

    init(timerManager: TimerManager) {
        self.tm = timerManager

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

        for b in presetButtons { b.target = self; b.action = #selector(presetHit) }
        customBtn.target = self; customBtn.action = #selector(showCustom)
        startBtn.target = self; startBtn.action = #selector(toggleTimer)
        resetBtn.target = self; resetBtn.action = #selector(doReset)

        tm.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &bag)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Layout

    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); layoutSubviews() }
    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        layoutSubviews()
    }

    private func layoutSubviews() {
        let w = bounds.width
        // y positions (from bottom), tested for no overlap:
        let arcY:    CGFloat = 187
        let arcH:    CGFloat = 130
        let linearY: CGFloat = 168
        let presetY: CGFloat = 128
        let btnY:    CGFloat = 78
        let resetY:  CGFloat = 83

        arcView.frame    = NSRect(x: (w - 220)/2, y: arcY,    width: 220, height: arcH)
        linearBar.frame  = NSRect(x: 48,            y: linearY, width: w - 96, height: 6)

        let bw: CGFloat = 58, bh: CGFloat = 28, gap: CGFloat = 6
        let totalW = CGFloat(presetButtons.count)*bw + CGFloat(presetButtons.count-1)*gap + 32
        var x = (w - totalW)/2
        for b in presetButtons {
            b.frame = NSRect(x: x, y: presetY, width: bw, height: bh)
            x += bw + gap
        }
        customBtn.frame = NSRect(x: x + 4, y: presetY, width: 28, height: 28)

        startBtn.frame = NSRect(x: (w - 250)/2, y: btnY,   width: 120, height: 38)
        resetBtn.frame = NSRect(x: startBtn.frame.maxX + 16, y: resetY, width: 100, height: 28)
    }

    // MARK: Actions

    @objc private func presetHit(_ sender: NSButton) {
        guard !tm.isRunning else { return }
        tm.setDuration(minutes: sender.tag)
    }
    @objc private func toggleTimer() { tm.isRunning ? tm.pause() : tm.start() }
    @objc private func doReset() { tm.reset() }

    // MARK: Custom duration

    @objc private func showCustom() {
        if customPanel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 280, height: 190),
                            styleMask: [.titled, .closable],
                            backing: .buffered, defer: false)
            p.title = "自定义时长"
            p.isReleasedWhenClosed = false
            p.level = .floating

            let c = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 190))

            // Hour stepper + field
            let hl = NSTextField(labelWithString: "小时")
            hl.frame = NSRect(x: 40, y: 120, width: 36, height: 16)
            c.addSubview(hl)

            hourStep = NSStepper(frame: NSRect(x: 32, y: 84, width: 20, height: 28))
            hourStep.maxValue = 3; hourStep.integerValue = 0
            hourStep.target = self; hourStep.action = #selector(onStep)
            c.addSubview(hourStep)

            hourFld = NSTextField(frame: NSRect(x: 60, y: 86, width: 30, height: 24))
            hourFld.isEditable = true; hourFld.stringValue = "0"; hourFld.alignment = .center
            c.addSubview(hourFld)

            // Minute stepper + field
            let ml = NSTextField(labelWithString: "分钟")
            ml.frame = NSRect(x: 148, y: 120, width: 36, height: 16)
            c.addSubview(ml)

            minStep = NSStepper(frame: NSRect(x: 142, y: 84, width: 20, height: 28))
            minStep.maxValue = 59; minStep.increment = 5; minStep.integerValue = 25
            minStep.target = self; minStep.action = #selector(onStep)
            c.addSubview(minStep)

            minFld = NSTextField(frame: NSRect(x: 167, y: 86, width: 30, height: 24))
            minFld.isEditable = true; minFld.stringValue = "25"; minFld.alignment = .center
            c.addSubview(minFld)

            // Total label
            let sum = NSTextField(labelWithString: "共 25 分钟")
            sum.frame = NSRect(x: 0, y: 50, width: 280, height: 16)
            sum.alignment = .center; sum.textColor = .secondaryLabelColor
            sum.identifier = NSUserInterfaceItemIdentifier("sum")
            c.addSubview(sum)

            // Buttons
            let cancel = NSButton(title: "取消", target: self, action: #selector(closeCustom))
            cancel.frame = NSRect(x: 68, y: 10, width: 80, height: 28)
            c.addSubview(cancel)

            let set = NSButton(title: "设置", target: self, action: #selector(applyCustom))
            set.frame = NSRect(x: 152, y: 10, width: 80, height: 28)
            set.keyEquivalent = "\r"
            c.addSubview(set)

            p.contentView = c
            customPanel = p
        }
        // Standalone window (not child) — ensures event handling works
        customPanel?.center()
        customPanel?.makeKeyAndOrderFront(nil)
    }

    @objc private func onStep() {
        hourFld.stringValue = "\(hourStep.integerValue)"
        minFld.stringValue = "\(minStep.integerValue)"
        let t = hourStep.integerValue * 60 + minStep.integerValue
        for v in customPanel?.contentView?.subviews ?? [] {
            if let f = v as? NSTextField, f.identifier?.rawValue == "sum" {
                f.stringValue = "共 \(t) 分钟"
            }
        }
    }

    @objc private func closeCustom() {
        customPanel?.close()
    }
    @objc private func applyCustom() {
        let t = max(1, hourStep.integerValue * 60 + minStep.integerValue)
        tm.setDuration(minutes: t)
        customPanel?.close()
    }

    // MARK: Refresh

    private func refresh() {
        let c = TimerManager.focusColor
        arcView.color = c
        arcView.update(progress: tm.progress, timeText: tm.displayTime)
        linearBar.progress = tm.progress
        linearBar.color = c

        let title = tm.isRunning ? "⏸  暂停" : "▶  开始"
        startBtn.layer?.cornerRadius = startBtn.frame.height / 2
        startBtn.layer?.backgroundColor = c.cgColor
        startBtn.attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 14, weight: .semibold)
        ])

        resetBtn.isEnabled = !(tm.remainingSeconds == tm.totalSeconds && !tm.isRunning)

        for b in presetButtons {
            let sel = tm.totalSeconds == b.tag * 60 && !tm.isRunning && !tm.isFinished
            b.layer?.cornerRadius = b.frame.height / 2
            b.layer?.backgroundColor = sel ? NSColor.controlAccentColor.cgColor : NSColor.quaternaryLabelColor.cgColor
            b.attributedTitle = NSAttributedString(string: b.title, attributes: [
                .foregroundColor: sel ? NSColor.white : NSColor.labelColor,
                .font: NSFont.systemFont(ofSize: 12, weight: sel ? .semibold : .regular)
            ])
        }
    }
}
