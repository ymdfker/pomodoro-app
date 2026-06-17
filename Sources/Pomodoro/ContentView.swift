import AppKit
import Combine

// MARK: - Full Circle Progress Ring

final class FullCircleView: NSView {
    var progress: Double = 1.0 { didSet { needsDisplay = true } }
    var color: NSColor = TimerManager.focusColor { didSet { needsDisplay = true } }

    private let ringWidth: CGFloat = 10
    private var timeField: NSTextField!
    private let digitHeight: CGFloat = 56  // matches 48pt mono font

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        timeField = NSTextField(labelWithString: "60:00")
        timeField.font = NSFont.monospacedDigitSystemFont(ofSize: 48, weight: .light)
        timeField.alignment = .center
        timeField.textColor = .labelColor
        timeField.backgroundColor = .clear
        timeField.isBezeled = false
        timeField.cell?.usesSingleLineMode = true
        addSubview(timeField)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        timeField.frame = NSRect(x: 0, y: (bounds.height - digitHeight)/2,
                                  width: bounds.width, height: digitHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = (min(bounds.width, bounds.height) / 2) - ringWidth

        // Background ring (full circle, faint)
        ctx.setStrokeColor(color.withAlphaComponent(0.12).cgColor)
        ctx.setLineWidth(ringWidth); ctx.setLineCap(.round)
        ctx.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius,
                                   width: radius * 2, height: radius * 2))
        ctx.strokePath()

        // Progress arc — starts at top (π/2), goes clockwise
        let startAngle: CGFloat = .pi / 2  // 12 o'clock
        let sweep = CGFloat.pi * 2 * CGFloat(progress)
        let endAngle = startAngle - sweep   // clockwise = decreasing angle

        let arc = CGMutablePath()
        arc.addArc(center: center, radius: radius,
                    startAngle: startAngle, endAngle: endAngle,
                    clockwise: true)
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(ringWidth); ctx.setLineCap(.round)
        ctx.addPath(arc); ctx.strokePath()
    }

    func update(progress: Double, timeText: String) {
        self.progress = progress; timeField.stringValue = timeText
    }
}

// MARK: - Content View

final class ContentView: NSView {
    private let tm: TimerManager
    private var bag = Set<AnyCancellable>()

    private let circleView: FullCircleView
    private var presetButtons: [NSButton] = []
    private let customBtn: NSButton
    private let startBtn: NSButton
    private let resetBtn: NSButton

    private let customRow = NSView()
    private var customField: NSTextField!
    private var unitUpBtn: NSButton!, unitDownBtn: NSButton!
    private var unitLabel: NSTextField!
    private var unitIdx = 1  // 0=s, 1=m, 2=h
    private var showingCustom = false
    private var spaceMonitor: Any?

    init(timerManager: TimerManager) {
        self.tm = timerManager

        circleView = FullCircleView(frame: .zero)

        startBtn = NSButton(image: NSImage(systemSymbolName: "play.fill", accessibilityDescription: "开始")!,
                             target: nil, action: nil)
        startBtn.bezelStyle = .regularSquare; startBtn.isBordered = false; startBtn.wantsLayer = true
        startBtn.contentTintColor = .white

        resetBtn = NSButton(image: NSImage(systemSymbolName: "arrow.counterclockwise", accessibilityDescription: "重置")!,
                             target: nil, action: nil)
        resetBtn.bezelStyle = .regularSquare; resetBtn.isBordered = false; resetBtn.wantsLayer = true

        customBtn = NSButton(image: NSImage(systemSymbolName: "gearshape", accessibilityDescription: "自定义")!,
                             target: nil, action: nil)
        customBtn.bezelStyle = .regularSquare; customBtn.isBordered = false

        super.init(frame: .zero)
        wantsLayer = true
        addSubview(circleView)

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

        // Set initial button shape (must be after frame is set)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let c = TimerManager.focusColor
            self.startBtn.layer?.cornerRadius = self.startBtn.frame.height / 2
            self.startBtn.layer?.backgroundColor = c.cgColor
            self.refresh()
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Custom row

    private func buildCustomRow() {
        customRow.isHidden = true
        // [field(48)+6+[m](14)+2+[▲▼ stack 14×24]+8+✓(30)+8+✕(30)] = 160pt, ox = 70
        let ox: CGFloat = 70
        let rowH: CGFloat = 48
        let midY = (rowH - 24) / 2

        customField = NSTextField(frame: NSRect(x: ox, y: (rowH - 20)/2, width: 48, height: 20))
        customField.stringValue = "0"; customField.font = NSFont.systemFont(ofSize: 14)
        customField.alignment = .center
        customField.cell?.usesSingleLineMode = true
        customField.isBordered = false
        customField.wantsLayer = true
        customField.layer?.cornerRadius = 12
        customField.layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
        customField.drawsBackground = false
        customField.focusRingType = .none
        customRow.addSubview(customField)

        unitUpBtn = NSButton(image: NSImage(systemSymbolName: "chevron.up", accessibilityDescription: nil)!,
                              target: self, action: #selector(unitUp))
        unitUpBtn.frame = NSRect(x: ox + 65, y: rowH - 2 - 12, width: 14, height: 12)
        unitUpBtn.isBordered = false; unitUpBtn.bezelStyle = .regularSquare
        customRow.addSubview(unitUpBtn)

        unitDownBtn = NSButton(image: NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)!,
                                target: self, action: #selector(unitDown))
        unitDownBtn.frame = NSRect(x: ox + 65, y: 2, width: 14, height: 12)
        unitDownBtn.isBordered = false; unitDownBtn.bezelStyle = .regularSquare
        customRow.addSubview(unitDownBtn)

        unitLabel = NSTextField(labelWithString: "m")
        unitLabel.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .medium)
        unitLabel.alignment = .center
        unitLabel.textColor = .labelColor
        unitLabel.frame = NSRect(x: ox + 62, y: midY - 4, width: 20, height: 24)
        customRow.addSubview(unitLabel)

        // ✓✕ — original positions
        let iconY = (rowH - 30)/2
        let set = NSButton(image: NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)!,
                            target: self, action: #selector(applyCustom))
        set.frame = NSRect(x: ox + 94, y: iconY, width: 30, height: 30)
        set.isBordered = false; set.bezelStyle = .regularSquare
        set.keyEquivalent = "\r"
        customRow.addSubview(set)

        let cancel = NSButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: nil)!,
                               target: self, action: #selector(hideCustom))
        cancel.frame = NSRect(x: ox + 122, y: iconY, width: 30, height: 30)
        cancel.isBordered = false; cancel.bezelStyle = .regularSquare
        customRow.addSubview(cancel)
    }

    // MARK: Layout

    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); layoutSubviews() }
    override func viewDidMoveToSuperview() { super.viewDidMoveToSuperview(); layoutSubviews() }

    private func layoutSubviews() {
        let w = bounds.width
        let circleY:  CGFloat = 128   // d=180, center=218 (30px below old arc center 248)
        let circleS:  CGFloat = 180
        let pickerY:  CGFloat =  83   // = startTop(53) + 15
        let startY:   CGFloat =  15

        circleView.frame = NSRect(x: (w - circleS)/2, y: circleY, width: circleS, height: circleS)

        let bw: CGFloat = 56, bh: CGFloat = 24, gap: CGFloat = 8
        let totalW = CGFloat(presetButtons.count)*bw + CGFloat(presetButtons.count-1)*gap + 32
        var x = (w - totalW)/2
        for b in presetButtons {
            b.frame = NSRect(x: x, y: pickerY, width: bw, height: bh); x += bw + gap
        }
        customBtn.frame  = NSRect(x: x + 4, y: pickerY, width: 26, height: 26)
        customRow.frame  = NSRect(x: 30, y: pickerY - 8, width: w - 60, height: 48)
        let rowH: CGFloat = 48
        unitLabel.frame = NSRect(x: 132, y: (rowH - 24)/2 - 4, width: 20, height: 24)
        startBtn.frame   = NSRect(x: (w - 44)/2, y: startY, width: 44, height: 44)
        resetBtn.frame   = NSRect(x: startBtn.frame.maxX + 12, y: startY, width: 32, height: 32)
    }

    // MARK: Actions

    @objc private func presetHit(_ sender: NSButton) {
        guard !tm.isRunning else { return }
        tm.setDuration(minutes: sender.tag); hideCustom()
    }
    @objc private func toggleTimer() { tm.isRunning ? tm.pause() : tm.start() }
    @objc private func doReset() { tm.reset() }

    @objc private func toggleCustom() {
        showingCustom.toggle(); customRow.isHidden = !showingCustom
        for b in presetButtons { b.isHidden = showingCustom }
        customBtn.isHidden = showingCustom
        if showingCustom {
            customField.stringValue = "0"
            unitIdx = 1; updateUnitState()
            DispatchQueue.main.async {
                self.window?.makeFirstResponder(self.customField)
                self.customField.selectText(nil)
            }
        }
    }
    @objc private func hideCustom() {
        showingCustom = false; customRow.isHidden = true
        for b in presetButtons { b.isHidden = false }; customBtn.isHidden = false
    }
    private let unitNames = ["s", "m", "h"]

    @objc private func unitUp() {
        guard unitIdx < 2 else { return }
        unitIdx += 1; updateUnitState()
    }
    @objc private func unitDown() {
        guard unitIdx > 0 else { return }
        unitIdx -= 1; updateUnitState()
    }
    private func updateUnitState() {
        unitLabel.stringValue = unitNames[unitIdx]
        unitUpBtn.isEnabled = unitIdx < 2
        unitDownBtn.isEnabled = unitIdx > 0
    }

    @objc private func applyCustom() {
        let raw = Double(customField.stringValue.replacingOccurrences(of: ",", with: ".")) ?? 0
        guard raw > 0 else { hideCustom(); return }
        let unit = unitLabel.stringValue
        let totalSeconds: Int
        switch unit {
        case "s": totalSeconds = Int(round(raw))
        case "h": totalSeconds = Int(round(raw * 3600))
        default:  totalSeconds = Int(round(raw * 60))
        }
        tm.setDurationSeconds(min(36000, max(1, totalSeconds)))
        tm.start(); hideCustom()
    }

    // MARK: Space key

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        spaceMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] ev in
            if ev.keyCode == 49, self?.window?.isKeyWindow == true {
                self?.toggleTimer(); return nil
            }
            return ev
        }
    }
    deinit { if let m = spaceMonitor { NSEvent.removeMonitor(m) } }

    // MARK: Refresh

    private func refresh() {
        let c = TimerManager.focusColor
        circleView.color = c; circleView.update(progress: tm.progress, timeText: tm.displayTime)

        let iconName = tm.isRunning ? "pause.fill" : "play.fill"
        startBtn.image = NSImage(systemSymbolName: iconName, accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 18, weight: .semibold))
        startBtn.contentTintColor = .white
        startBtn.layer?.cornerRadius = startBtn.frame.height / 2
        startBtn.layer?.backgroundColor = c.cgColor

        resetBtn.image = NSImage(systemSymbolName: "arrow.counterclockwise", accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14, weight: .medium))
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
