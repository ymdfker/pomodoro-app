# macOS 番茄钟 — 设计规格

**日期:** 2026-06-16
**状态:** 已确认

## 1. 概述

macOS 原生番茄钟应用。SwiftUI + AppKit 构建，毛玻璃视觉风格，支持状态栏进度指示器和系统通知。

## 2. 技术栈

| 层 | 选型 |
|---|------|
| UI 框架 | SwiftUI (窗口主体) + AppKit (NSStatusItem 状态栏) |
| 混编桥接 | NSHostingView / NSViewRepresentable |
| 通知 | UserNotifications + NSSound |
| 打包 | Xcode .app → create-dmg → .dmg |
| 最低版本 | macOS 13 (Ventura) |
| 语言 | Swift 5.8+ |

## 3. 架构

```
PomodoroApp (SwiftUI App entry)
├── ContentView
│   ├── ModePicker (专注 / 休息 / 自定义)
│   ├── ArcProgressView (半圆弧进度 + 时间文字)
│   ├── LinearProgressBar (水平进度条)
│   ├── PresetButtons (15/25/45/60 + 自定义)
│   └── ControlButtons (开始/暂停, 重置)
├── TimerManager (ObservableObject — 核心状态)
│   ├── mode, remainingSeconds, totalSeconds, isRunning
│   ├── timer: Timer.TimerPublisher
│   └── progress: Double
├── MenuBarManager (NSStatusItem 管理)
│   ├── custom NSView: 水平条 + 时间文字
│   └── click → toggle window visibility
└── NotificationManager
    ├── requestAuth()
    ├── fire(title, body) → UNNotification
    └── playEndSound() → NSSound
```

## 4. 组件详设

### 4.1 ContentView (主窗口)

- 窗口大小: 360×360pt (不可调整)
- 背景: NSVisualEffectView (.underWindowBackground)
- 圆角: 16pt, 无标题栏
- 布局: VStack, 间距统一

### 4.2 ModePicker

- 片状分段选择器 (SwiftUI Picker, `.segmented`)
- 三个选项: "专注" (25min), "休息" (5min), "自定义"
- 切换时更新 TimerManager.mode 和 totalSeconds

### 4.3 ArcProgressView

- 半圆弧: 底部开口, 从 180° 到 0° (左到右)
- 弧线宽度: 8pt
- 颜色: 专注=红色(#FF6B6B), 休息=绿色(#51CF66), 自定义=蓝色(#4DABF7)
- 中心显示: `MM:SS` 大号 SF Mono 数字

### 4.4 LinearProgressBar

- 圆弧下方 20pt
- 高度 6pt, 圆角 3pt
- 颜色跟随模式
- 从右到左消退 (trailing → leading)

### 4.5 PresetButtons

- 水平排列: [15m] [25m] [45m] [60m] [⚙]
- 当前选中高亮 (filled capsule, accent color)
- 未选中: 镂空 capsule
- 点击⚙: 弹出 Sheet, 内含 H/M Stepper (1-120 分钟范围)

### 4.6 ControlButtons

- ▶ 开始/⏸ 暂停: 主要按钮, accent color 填充
- ↺ 重置: 次要按钮, 灰色镂空

### 4.7 MenuBarManager (状态栏)

- NSStatusItem, 固定长度 120pt
- 自定义 NSView: 灰色底条 + 彩色进度条 (从右消退)
- 进度条上方居中显示文字: "25min"
- 点击: `NSApp.activate(ignoringOtherApps:)` + window.makeKeyAndOrderFront

### 4.8 NotificationManager

- 系统音效: `NSSound(named: .init("Glass"))` — macOS 计时器完成音
- 通知内容: "🍅 番茄钟完成!" / "专注了 X 分钟"
- 请求权限: UNUserNotificationCenter.requestAuthorization

## 5. 状态机

```
                    ▶ 开始
IDLE ────────────────────────────► RUNNING
  ▲                                   │
  │  ↺ 重置                           │ ⏸ 暂停
  │                                   ▼
  ◄─────────────────────────── PAUSED
              ↺ 重置
                     
RUNNING ─── remaining==0 ───► NOTIFYING (播声音+通知) ───► IDLE
```

## 6. 番茄钟循环模式

- 开始专注 → 完成 → 自动切换到休息模式 → 开始休息 → 完成 → 提示循环完成
- 每次切换伴随通知
- 用户可在通知后手动开始下一阶段

## 7. 图标设计

- .icns 格式, 包含 16×16 到 512×512@2x
- 番茄造型: 圆形红色主体 + 绿色茎叶
- macOS Big Sur 风格: 圆角矩形底板, 轻微阴影, 扁平色彩
- 生成方式: 程序化绘制 (Core Graphics / SwiftUI Canvas → PNG → iconutil)

## 8. 构建 & 打包

1. `xcodebuild -project Pomodoro.xcodeproj -scheme Pomodoro archive`
2. 复制 .app 到临时目录
3. `create-dmg` 生成 .dmg, 带 Applications 快捷方式链接
4. 输出: `Pomodoro-1.0.dmg`

## 9. 测试清单

- [ ] 所有预设按钮设置正确时长
- [ ] 自定义时长 Stepper 正常工作
- [ ] 倒计时精度 (对比系统时钟, 偏差 < 1s)
- [ ] 暂停/恢复正确
- [ ] 重置回到初始值
- [ ] 倒计时归零触发通知 + 音效
- [ ] 状态栏进度条同步更新
- [ ] 状态栏点击显示/隐藏窗口
- [ ] 毛玻璃背景在 Light/Dark 模式下正确
- [ ] DMG 挂载后 .app 可运行

## 10. 不做 (v1)

- 菜单栏额外菜单 (仅状态栏指示器)
- 统计/历史记录
- 快捷键
- 多个定时器同时运行
- iCloud 同步
- 开机启动
