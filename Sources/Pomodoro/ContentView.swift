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
    override func layout() { super.layout(); timeField.frame = bounds }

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
        self.progress = progress; timeField.stringValue = timeText
    }
}

// MARK: - Linear Progress Bar

final class LinearProgressBar: NSView {
    var progress: Double = 1.0 { didSet { update() } }
    var color: NSColor = TimerManager.focusColor { didSet { update() } }
    private let track = CALayer(), bar = CALayer()
    override init(frame: NSRect) {
        super.init(frame: frame); wantsLayer = true
        layer?.addSublayer(track); layer?.addSublayer(bar)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); track.frame = bounds; track.cornerRadius = 3; track.backgroundColor = color.withAlphaComponent(0.15).cgColor; update() }
    private func update() {
        let w = max(6, bounds.width * CGFloat(progress))
        bar.frame = CGRect(x: 0, y: 0, width: w, height: bounds.height)
        bar.cornerRadius = 3; bar.backgroundColor = color.cgColor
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

    // Inline custom duration controls (shown/hidden instead of floating panel)
    private let customRow = NSView()
    private var hourStep: NSStepper!, minStep: NSStepper!
    private var hourFld: NSTextField!, minFld: NSTextField!
    private var sumLabel: NSTextField!
    private var applyBtn: NSButton!
    private var showingCustom = false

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
        addSubview(customRow)
        addSubview(startBtn)
        addSubview(resetBtn)

        // Build custom row
        buildCustomRow()

        for b in presetButtons { b.target = self; b.action = #selector(presetHit) }
        customBtn.target = self; customBtn.action = #selector(toggleCustom)
        startBtn.target = self; startBtn.action = #selector(toggleTimer)
        resetBtn.target = self; resetBtn.action = #selector(doReset)

        tm.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &bag)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Custom row build

    private func buildCustomRow() {
        customRow.isHidden = true
        customRow.wantsLayer = true

        hourStep = NSStepper(frame: NSRect(x: 18, y: 0, width: 20, height: 28))
        hourStep.maxValue = 3; hourStep.integerValue = 0
        hourStep.target = self; hourStep.action = #selector(onCustomStep)
        customRow.addSubview(hourStep)

        hourFld = NSTextField(frame: NSRect(x: 42, y: 2, width: 24, height: 22))
        hourFld.isEditable = true; hourFld.stringValue = "0"; hourFld.alignment = .center
        hourFld.font = NSFont.systemFont(ofSize: 12)
        customRow.addSubview(hourFld)

        let hl = NSTextField(labelWithString: "h")
        hl.frame = NSRect(x: 68, y: 4, width: 12, height: 16)
        hl.font = NSFont.systemFont(ofSize: 10); hl.textColor = .secondaryLabelColor
        customRow.addSubview(hl)

        minStep = NSStepper(frame: NSRect(x: 90, y: 0, width: 20, height: 28))
        minStep.maxValue = 59; minStep.increment = 5; minStep.integerValue = 25
        minStep.target = self; minStep.action = #selector(onCustomStep)
        customRow.addSubview(minStep)

        minFld = NSTextField(frame: NSRect(x: 114, y: 2, width: 24, height: 22))
        minFld.isEditable = true; minFld.stringValue = "25"; minFld.alignment = .center
        minFld.font = NSFont.systemFont(ofSize: 12)
        customRow.addSubview(minFld)

        let ml = NSTextField(labelWithString: "m")
        ml.frame = NSRect(x: 140, y: 4, width: 12, height: 16)
        ml.font = NSFont.systemFont(ofSize: 10); ml.textColor = .secondaryLabelColor
        customRow.addSubview(ml)

        sumLabel = NSTextField(labelWithString: "= 25m")
        sumLabel.frame = NSRect(x: 158, y: 4, width: 50, height: 16)
        sumLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        sumLabel.textColor = .secondaryLabelColor
        customRow.addSubview(sumLabel)

        applyBtn = NSButton(title: "设置", target: self, action: #selector(applyCustom))
        applyBtn.frame = NSRect(x: 218, y: 0, width: 60, height: 24)
        applyBtn.bezelStyle = .rounded
        applyBtn.controlSize = .small
        customRow.addSubview(applyBtn)

        let cancel = NSButton(title: "取消", target: self, action: #selector(hideCustom))
        cancel.frame = NSRect(x: 280, y: 0, width: 50, height: 24)
        cancel.bezelStyle = .rounded; cancel.controlSize = .small
        customRow.addSubview(cancel)
    }

    // MARK: Layout

    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); layoutSubviews() }
    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        layoutSubviews()
    }

    private func layoutSubviews() {
        let w = bounds.width
        // Fixed positions — no conditional shifting.
        // customRow sits between presets and buttons; when hidden, space remains.
        let arcY:    CGFloat = 133
        let arcH:    CGFloat = 115
        let linearY: CGFloat = 118
        let presetY: CGFloat =  86
        let customY: CGFloat =  54
        let startY:  CGFloat =  14

        arcView.frame   = NSRect(x: (w - 220)/2, y: arcY,    width: 220, height: arcH)
        linearBar.frame = NSRect(x: 48,            y: linearY, width: w - 96, height: 6)

        let bw: CGFloat = 58, bh: CGFloat = 24, gap: CGFloat = 6
        let totalW = CGFloat(presetButtons.count)*bw + CGFloat(presetButtons.count-1)*gap + 32
        var x = (w - totalW)/2
        for b in presetButtons {
            b.frame = NSRect(x: x, y: presetY, width: bw, height: bh); x += bw + gap
        }
        customBtn.frame = NSRect(x: x + 4, y: presetY, width: 26, height: 26)

        customRow.frame = NSRect(x: 15, y: customY, width: w - 30, height: 28)
        startBtn.frame  = NSRect(x: (w - 250)/2, y: startY,   width: 120, height: 36)
        resetBtn.frame  = NSRect(x: startBtn.frame.maxX + 16, y: startY + 4, width: 100, height: 26)
    }

    // MARK: Actions

    @objc private func presetHit(_ sender: NSButton) {
        guard !tm.isRunning else { return }
        tm.setDuration(minutes: sender.tag)
        hideCustom()
    }
    @objc private func toggleTimer() { tm.isRunning ? tm.pause() : tm.start() }

    @objc private func doReset() {
        // Wire reset action — done in init
    }

    // Custom duration
    @objc private func toggleCustom() {
        showingCustom.toggle()
        customRow.isHidden = !showingCustom
        if showingCustom && tm.isRunning { tm.pause() }
        layoutSubviews()
    }
    @objc private func hideCustom() { if showingCustom { toggleCustom() } }
    @objc private func onCustomStep() {
        hourFld.stringValue = "\(hourStep.integerValue)"
        minFld.stringValue = "\(minStep.integerValue)"
        let t = hourStep.integerValue * 60 + minStep.integerValue
        sumLabel.stringValue = "= \(t)m"
    }
    @objc private func applyCustom() {
        let t = max(1, hourStep.integerValue * 60 + minStep.integerValue)
        tm.setDuration(minutes: t)
        hideCustom()
    }

    // MARK: Refresh

    private func refresh() {
        let c = TimerManager.focusColor
        arcView.color = c; arcView.update(progress: tm.progress, timeText: tm.displayTime)
        linearBar.progress = tm.progress; linearBar.color = c

        let title = tm.isRunning ? "⏸  暂停" : "▶  开始"
        startBtn.layer?.cornerRadius = startBtn.frame.height / 2; startBtn.layer?.backgroundColor = c.cgColor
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
