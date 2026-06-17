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
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Custom row

    private func buildCustomRow() {
        customRow.isHidden = true
        // [field(42)] [m(14)] [▲▼(14)] [设置(50)] [取消(50)] = 190pt, ox = 55
        let ox: CGFloat = 55

        customField = NSTextField(frame: NSRect(x: ox, y: 4, width: 42, height: 22))
        customField.stringValue = "0"; customField.font = NSFont.systemFont(ofSize: 13)
        customField.alignment = .center
        customField.isBordered = true; customField.bezelStyle = .roundedBezel
        customRow.addSubview(customField)

        unitLabel = NSTextField(labelWithString: "m")
        unitLabel.frame = NSRect(x: ox + 48, y: 6, width: 14, height: 16)
        unitLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        unitLabel.alignment = .center; unitLabel.textColor = .labelColor
        unitLabel.backgroundColor = .clear
        customRow.addSubview(unitLabel)

        // Chevrons stacked at right of unit label (y: ▲=18, ▼=4, both h=8)
        unitUpBtn = NSButton(image: NSImage(systemSymbolName: "chevron.up", accessibilityDescription: "↑")!,
                              target: self, action: #selector(unitUp))
        unitUpBtn.frame = NSRect(x: ox + 66, y: 18, width: 14, height: 8)
        unitUpBtn.isBordered = false; unitUpBtn.bezelStyle = .inline
        customRow.addSubview(unitUpBtn)

        unitDownBtn = NSButton(image: NSImage(systemSymbolName: "chevron.down", accessibilityDescription: "↓")!,
                                target: self, action: #selector(unitDown))
        unitDownBtn.frame = NSRect(x: ox + 66, y: 4, width: 14, height: 8)
        unitDownBtn.isBordered = false; unitDownBtn.bezelStyle = .inline
        customRow.addSubview(unitDownBtn)

        // "设置" button
        let set = NSButton(title: "设置", target: self, action: #selector(applyCustom))
        set.frame = NSRect(x: ox + 86, y: 2, width: 50, height: 24)
        set.bezelStyle = .regularSquare; set.isBordered = false; set.wantsLayer = true
        set.layer?.cornerRadius = 12
        set.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
        set.attributedTitle = NSAttributedString(string: "设置", attributes: [
            .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12, weight: .medium)
        ])
        set.keyEquivalent = "\r"
        customRow.addSubview(set)

        // "取消" button
        let cancel = NSButton(title: "取消", target: self, action: #selector(hideCustom))
        cancel.frame = NSRect(x: ox + 140, y: 2, width: 50, height: 24)
        cancel.bezelStyle = .regularSquare; cancel.isBordered = false; cancel.wantsLayer = true
        cancel.layer?.cornerRadius = 12
        cancel.layer?.backgroundColor = NSColor.quaternaryLabelColor.cgColor
        cancel.attributedTitle = NSAttributedString(string: "取消", attributes: [
            .foregroundColor: NSColor.labelColor, .font: NSFont.systemFont(ofSize: 12, weight: .regular)
        ])
        customRow.addSubview(cancel)
    }

    // MARK: Layout

    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); layoutSubviews() }
    override func viewDidMoveToSuperview() { super.viewDidMoveToSuperview(); layoutSubviews() }

    private func layoutSubviews() {
        let w = bounds.width
        let circleY:  CGFloat = 128   // d=180, center=218 (30px below old arc center 248)
        let circleS:  CGFloat = 180
        let pickerY:  CGFloat =  68   // = startTop(53) + 15
        let startY:   CGFloat =  15

        circleView.frame = NSRect(x: (w - circleS)/2, y: circleY, width: circleS, height: circleS)

        let bw: CGFloat = 56, bh: CGFloat = 24, gap: CGFloat = 8
        let totalW = CGFloat(presetButtons.count)*bw + CGFloat(presetButtons.count-1)*gap + 32
        var x = (w - totalW)/2
        for b in presetButtons {
            b.frame = NSRect(x: x, y: pickerY, width: bw, height: bh); x += bw + gap
        }
        customBtn.frame  = NSRect(x: x + 4, y: pickerY, width: 26, height: 26)
        customRow.frame  = NSRect(x: 30, y: pickerY - 2, width: w - 60, height: 30)
        let pairW: CGFloat = 86  // start(42) + gap(12) + reset(32)
        startBtn.frame   = NSRect(x: (w - pairW)/2, y: startY + 2, width: 42, height: 42)
        resetBtn.frame   = NSRect(x: startBtn.frame.maxX + 12, y: startY + 10, width: 32, height: 32)
    }

    // MARK: Actions

    @objc private func presetHit(_ sender: NSButton) {
        guard !tm.isRunning else { return }
        tm.setDuration(minutes: sender.tag); hideCustom()
    }
    @objc private func toggleTimer() {
        // Spring scale animation
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            ctx.allowsImplicitAnimation = true
            startBtn.layer?.transform = CATransform3DMakeScale(0.85, 0.85, 1)
        } completionHandler: {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                ctx.allowsImplicitAnimation = true
                self.startBtn.layer?.transform = CATransform3DIdentity
            }
        }
        tm.isRunning ? tm.pause() : tm.start()
    }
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
            if ev.keyCode == 49, self?.window?.isKeyWindow == true { self?.toggleTimer(); return nil }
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
        // Tomato red gradient: slightly darker at bottom
        startBtn.layer?.backgroundColor = c.cgColor
        // Subtle shadow for depth
        startBtn.layer?.shadowColor = NSColor.black.withAlphaComponent(0.3).cgColor
        startBtn.layer?.shadowOffset = CGSize(width: 0, height: 2)
        startBtn.layer?.shadowRadius = 4
        startBtn.layer?.shadowOpacity = 1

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
