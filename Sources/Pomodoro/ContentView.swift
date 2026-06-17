import AppKit
import Combine

// MARK: - Tomato Button

final class TomatoButton: NSView {
    var isRunning = false { didSet { needsDisplay = true } }
    var onClick: (() -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        let tap = NSClickGestureRecognizer(target: self, action: #selector(tapped))
        addGestureRecognizer(tap)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let r = bounds
        let cx = r.midX, cy = r.midY
        let bodyR = min(r.width, r.height) / 2 - 2

        // Shadow
        ctx.setShadow(offset: CGSize(width: 0, height: 2), blur: 5,
                       color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.3))

        // Tomato body (red gradient circle)
        let body = CGPath(ellipseIn: CGRect(x: cx - bodyR, y: cy - bodyR - 1,
                                             width: bodyR*2, height: bodyR*2), transform: nil)
        ctx.addPath(body); ctx.clip()
        let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [CGColor(red: 0.95, green: 0.32, blue: 0.22, alpha: 1),
                                        CGColor(red: 0.82, green: 0.18, blue: 0.12, alpha: 1)] as CFArray,
                               locations: [0, 1])!
        ctx.drawLinearGradient(grad, start: CGPoint(x: cx, y: r.maxY),
                               end: CGPoint(x: cx, y: r.minY), options: [])
        ctx.resetClip()

        // Highlight
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.15))
        ctx.addEllipse(in: CGRect(x: cx - bodyR*0.4, y: cy + bodyR*0.15, width: bodyR*0.7, height: bodyR*0.45))
        ctx.fillPath()

        // Green leaf
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setFillColor(CGColor(red: 0.28, green: 0.75, blue: 0.32, alpha: 1))
        let leaf = CGMutablePath()
        leaf.move(to: CGPoint(x: cx, y: cy + bodyR - 2))
        leaf.addCurve(to: CGPoint(x: cx - 6, y: cy + bodyR + 7),
                       control1: CGPoint(x: cx - 3, y: cy + bodyR),
                       control2: CGPoint(x: cx - 5, y: cy + bodyR + 4))
        leaf.addCurve(to: CGPoint(x: cx, y: cy + bodyR - 2),
                       control1: CGPoint(x: cx - 7, y: cy + bodyR + 9),
                       control2: CGPoint(x: cx - 2, y: cy + bodyR + 2))
        ctx.addPath(leaf); ctx.fillPath()

        let leaf2 = CGMutablePath()
        leaf2.move(to: CGPoint(x: cx, y: cy + bodyR - 2))
        leaf2.addCurve(to: CGPoint(x: cx + 6, y: cy + bodyR + 8),
                        control1: CGPoint(x: cx + 3, y: cy + bodyR),
                        control2: CGPoint(x: cx + 5, y: cy + bodyR + 4))
        leaf2.addCurve(to: CGPoint(x: cx, y: cy + bodyR - 2),
                        control1: CGPoint(x: cx + 7, y: cy + bodyR + 10),
                        control2: CGPoint(x: cx + 2, y: cy + bodyR + 2))
        ctx.addPath(leaf2); ctx.fillPath()

        // Play/Pause symbol
        let symName = isRunning ? "pause.fill" : "play.fill"
        if let sym = NSImage(systemSymbolName: symName, accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: bodyR * 0.7, weight: .semibold)) {
            let symRect = NSRect(x: cx - sym.size.width/2, y: cy - sym.size.height/2 - 3,
                                  width: sym.size.width, height: sym.size.height)
            sym.draw(in: symRect, from: .zero, operation: .sourceOver, fraction: 1)
        }
    }

    @objc private func tapped() {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12; ctx.allowsImplicitAnimation = true
            layer?.transform = CATransform3DMakeScale(0.85, 0.85, 1)
        } completionHandler: {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18; ctx.allowsImplicitAnimation = true
                self.layer?.transform = CATransform3DIdentity
            }
        }
        onClick?()
    }

    func refresh(_ running: Bool) {
        isRunning = running
    }
}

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
    private let startBtn: TomatoButton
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

        startBtn = TomatoButton(frame: NSRect(x: 0, y: 0, width: 44, height: 44))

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
        startBtn.onClick = { [weak self] in self?.toggleTimer() }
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
        startBtn.frame   = NSRect(x: (w - 44)/2, y: startY, width: 44, height: 44)
        resetBtn.frame   = NSRect(x: startBtn.frame.maxX + 12, y: startY + 8, width: 32, height: 32)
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
                self?.startBtn.onClick?(); return nil
            }
            return ev
        }
    }
    deinit { if let m = spaceMonitor { NSEvent.removeMonitor(m) } }

    // MARK: Refresh

    private func refresh() {
        let c = TimerManager.focusColor
        circleView.color = c; circleView.update(progress: tm.progress, timeText: tm.displayTime)

        startBtn.refresh(tm.isRunning)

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
