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
        ctx.setLineWidth(arcWidth); ctx.setLineCap(.round); ctx.addPath(bg); ctx.strokePath()

        let sweep = CGFloat.pi * CGFloat(progress)
        let pg = CGMutablePath()
        pg.addArc(center: center, radius: radius, startAngle: .pi, endAngle: .pi - sweep, clockwise: false)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(arcWidth); ctx.setLineCap(.round); ctx.addPath(pg); ctx.strokePath()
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

    // Inline custom row — just a text field + set/cancel buttons
    private let customRow = NSView()
    private var customField: NSTextField!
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

    // MARK: Custom row

    private func buildCustomRow() {
        customRow.isHidden = true

        // customRow width = 360 - 60 = 300. Content: 189pt. offset = (300-189)/2 = 55
        let offsetX: CGFloat = 55

        customField = NSTextField(frame: NSRect(x: offsetX, y: 0, width: 40, height: 24))
        customField.stringValue = "0"
        customField.font = NSFont.systemFont(ofSize: 14)
        customField.alignment = .center
        customField.target = self
        customField.action = #selector(applyCustom)
        customRow.addSubview(customField)

        let minLbl = NSTextField(labelWithString: "min")
        minLbl.frame = NSRect(x: offsetX + 44, y: 2, width: 24, height: 16)
        minLbl.font = NSFont.systemFont(ofSize: 11); minLbl.textColor = .secondaryLabelColor
        customRow.addSubview(minLbl)

        let set = NSButton(title: "设置", target: self, action: #selector(applyCustom))
        set.frame = NSRect(x: offsetX + 72, y: 0, width: 55, height: 24)
        set.bezelStyle = .rounded; set.controlSize = .small
        customRow.addSubview(set)

        let cancel = NSButton(title: "取消", target: self, action: #selector(hideCustom))
        cancel.frame = NSRect(x: offsetX + 131, y: 0, width: 55, height: 24)
        cancel.bezelStyle = .rounded; cancel.controlSize = .small
        customRow.addSubview(cancel)
    }

    // MARK: Layout — square 360×360

    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); layoutSubviews() }
    override func viewDidMoveToSuperview() { super.viewDidMoveToSuperview(); layoutSubviews() }

    private func layoutSubviews() {
        let w = bounds.width
        // preset row and custom row share same y — only one visible at a time
        let arcY:    CGFloat = 130
        let arcH:    CGFloat = 130
        let linearY: CGFloat = 103
        let pickerY: CGFloat =  68   // = startTop(53) + 15
        let startY:  CGFloat =  15

        arcView.frame   = NSRect(x: (w - 220)/2, y: arcY,    width: 220, height: arcH)
        linearBar.frame = NSRect(x: 48,            y: linearY, width: w - 96, height: 6)

        let bw: CGFloat = 56, bh: CGFloat = 24, gap: CGFloat = 8
        let totalW = CGFloat(presetButtons.count)*bw + CGFloat(presetButtons.count-1)*gap + 32
        var x = (w - totalW)/2
        for b in presetButtons {
            b.frame = NSRect(x: x, y: pickerY, width: bw, height: bh); x += bw + gap
        }
        customBtn.frame = NSRect(x: x + 4, y: pickerY, width: 26, height: 26)

        customRow.frame = NSRect(x: 30, y: pickerY, width: w - 60, height: 26)
        startBtn.frame  = NSRect(x: (w - 250)/2, y: startY, width: 120, height: 38)
        resetBtn.frame  = NSRect(x: startBtn.frame.maxX + 20, y: startY + 6, width: 100, height: 26)
    }

    // MARK: Actions

    @objc private func presetHit(_ sender: NSButton) {
        guard !tm.isRunning else { return }
        tm.setDuration(minutes: sender.tag); hideCustom()
    }
    @objc private func toggleTimer() { tm.isRunning ? tm.pause() : tm.start() }

    // Space bar toggles timer globally within this window
    private var spaceMonitor: Any?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        spaceMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 49, self?.window?.isKeyWindow == true {
                self?.toggleTimer()
                return nil
            }
            return event
        }
    }
    deinit {
        if let m = spaceMonitor { NSEvent.removeMonitor(m) }
    }
    @objc private func doReset() { tm.reset() }

    @objc private func toggleCustom() {
        showingCustom.toggle()
        customRow.isHidden = !showingCustom
        // Hide presets + gear when custom shown (same row position)
        for b in presetButtons { b.isHidden = showingCustom }
        customBtn.isHidden = showingCustom
        if showingCustom {
            customField.stringValue = "0"
            DispatchQueue.main.async {
                self.window?.makeFirstResponder(self.customField)
                self.customField.selectText(nil)
            }
        }
    }
    @objc private func hideCustom() {
        showingCustom = false; customRow.isHidden = true
        for b in presetButtons { b.isHidden = false }
        customBtn.isHidden = false
    }
    @objc private func applyCustom() {
        let val = Int(customField.stringValue) ?? 25
        tm.setDuration(minutes: max(1, min(240, val)))
        hideCustom()
    }
    @objc private func doEnter(_ sender: NSTextField) { applyCustom() }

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
