import AppKit
import ServiceManagement

@MainActor
final class CalendarController: NSObject, NSApplicationDelegate, NSMenuDelegate {
  let store = Storage()
  var position = Position()
  var cache = Cache()
  var geminiCache = GeminiCache()
  var ui = ScreenState()
  var snapshot = Snapshot(Cache(), Date())
  var geminiSnapshot = GeminiSnapshot(GeminiCache(), Date())
  private var geminiBusy = false
  private var codexBusy = false
  private var forecastBusy = false
  private var agBackupBusy = false
  private var manualCodexPending = false
  private var manualGeminiPending = false
  private var manualForecastPending = false
  private var manualAgBackupPending = false
  private var manualCodexError: String?
  private var manualGeminiError: String?
  private var manualBackupFailed = false
  private var manualBackupSucceeded = false
  private var panel: DesktopPanel!
  private var widget: CalendarModel!
  private var menuItem: NSStatusItem!
  private var clockTimer, toastTimer: Timer?
  private var sizeUpdate: DispatchWorkItem?
  private let desktopLevel = NSWindow.Level(
    rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

  func applicationDidFinishLaunching(_ notification: Notification) {
    position = store.read("position.json") ?? Position()
    ui.locked = position.locked
    ui.deeper = position.deeper ?? false
    ui.provider = position.activeProvider ?? .codex
    ui.showDesktopWindow = position.showDesktopWindow ?? false
    ui.unreadCodex = position.unreadCodex ?? false
    ui.unreadGemini = position.unreadGemini ?? false
    cache = store.load()
    geminiCache = store.loadGemini()
    let now = Date()
    snapshot = Snapshot(cache, now)
    geminiSnapshot = GeminiSnapshot(geminiCache, now)
    var initializedSeen = false
    if position.seenCodexID == nil, let id = snapshot.latestID {
      position.seenCodexID = id
      initializedSeen = true
    }
    if position.seenGeminiID == nil, let id = geminiSnapshot.latestID {
      position.seenGeminiID = id
      initializedSeen = true
    }
    if initializedSeen { savePosition() }
    let initialScreen = targetScreen()
    ui.panelWidth = WidgetMetrics.panelWidth(on: initialScreen)
    panel = DesktopPanel(
      contentRect: box(0, 0, CGFloat(ui.panelWidth), CGFloat(Span.week.height)),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    panel.title = "额度重置日历"
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    panel.isFloatingPanel = false
    panel.isReleasedWhenClosed = false
    panel.acceptsMouseMovedEvents = true
    panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    panel.animationBehavior = .none
    panel.calendar = self
    PointingHandTracker.shared.hostWindow = panel
    PointingHandTracker.shared.enableBackgroundCursorSupport()
    widget = CalendarModel(ui, snapshot, geminiSnapshot)
    widget.controller = self
    panel.contentView = widget.makeContainer()
    if let screen = initialScreen, position.savedWidth != Double(ui.panelWidth) {
      position.adoptCompactWidth(on: screen.visibleFrame, width: ui.panelWidth)
      if position.x != nil { savePosition() }
    }
    place()
    menuItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let button = menuItem.button {
      button.image = Self.makeMenuBarIcon()
      button.toolTip = "额度重置日历"
      button.setAccessibilityLabel("额度重置日历")
      button.target = self
      button.action = #selector(menuPressed(_:))
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(screenChanged),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    center.addObserver(
      self, selector: #selector(screenChanged),
      name: NSWindow.didChangeBackingPropertiesNotification, object: panel)
    center.addObserver(
      self, selector: #selector(timeChanged), name: .NSSystemClockDidChange, object: nil)
    let workspace = NSWorkspace.shared.notificationCenter
    workspace.addObserver(
      self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
    workspace.addObserver(
      self, selector: #selector(screenChanged), name: NSWorkspace.activeSpaceDidChangeNotification,
      object: nil)
    workspace.addObserver(
      self, selector: #selector(screenChanged),
      name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    center.addObserver(
      self, selector: #selector(screenChanged), name: NSColor.systemColorsDidChangeNotification,
      object: nil)
    panel.level = desktopLevel
    if ui.showDesktopWindow {
      widget.presentPanel(panel, level: desktopLevel, anchorScreenX: statusItemScreenX())
    } else {
      panel.orderOut(nil)
    }
    refresh(false)
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if panel != nil && (!panel.isVisible || widget.isHiding) {
      reveal(.main, level: ui.showDesktopWindow ? desktopLevel : .floating)
    }
    return false
  }
  func applicationWillTerminate(_ notification: Notification) {
    clockTimer?.invalidate()
    toastTimer?.invalidate()
    sizeUpdate?.cancel()
    widget?.cancelSpan()
    if let menuItem { NSStatusBar.system.removeStatusItem(menuItem) }
  }
  private static func makeMenuBarIcon() -> NSImage {
    let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
      guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
      ctx.setAllowsAntialiasing(true)
      ctx.setShouldAntialias(true)

      let left: CGFloat = 2.6, right: CGFloat = 15.0, bot: CGFloat = 2.5, top: CGFloat = 13.0
      let r: CGFloat = 2.5
      let lw: CGFloat = 1.45

      ctx.saveGState()
      ctx.beginTransparencyLayer(auxiliaryInfo: nil)
      ctx.setStrokeColor(NSColor.black.cgColor)
      ctx.setLineWidth(lw)
      ctx.setLineCap(.round)
      ctx.setLineJoin(.round)

      let p = CGMutablePath()
      p.move(to: CGPoint(x: right, y: 5.8))
      p.addLine(to: CGPoint(x: right, y: bot + r))
      p.addArc(center: CGPoint(x: right - r, y: bot + r), radius: r, startAngle: 0, endAngle: -.pi / 2, clockwise: true)
      p.addLine(to: CGPoint(x: left + r, y: bot))
      p.addArc(center: CGPoint(x: left + r, y: bot + r), radius: r, startAngle: -.pi / 2, endAngle: .pi, clockwise: true)
      p.addLine(to: CGPoint(x: left, y: top - r))
      p.addArc(center: CGPoint(x: left + r, y: top - r), radius: r, startAngle: .pi, endAngle: .pi / 2, clockwise: true)
      p.addLine(to: CGPoint(x: right - r, y: top))
      p.addArc(center: CGPoint(x: right - r, y: top - r), radius: r, startAngle: .pi / 2, endAngle: 0, clockwise: true)
      let tip = CGPoint(x: right, y: 9.0)
      p.addLine(to: tip)
      ctx.addPath(p)
      ctx.strokePath()

      ctx.beginPath()
      ctx.move(to: CGPoint(x: tip.x - 1.9, y: tip.y + 1.9))
      ctx.addLine(to: tip)
      ctx.addLine(to: CGPoint(x: tip.x + 1.9, y: tip.y + 1.9))
      ctx.strokePath()

      for px in [CGFloat(5.8), CGFloat(11.8)] {
        ctx.beginPath()
        ctx.move(to: CGPoint(x: px, y: top + 1.85))
        ctx.addLine(to: CGPoint(x: px, y: top + 2.95))
        ctx.strokePath()
      }

      ctx.beginPath()
      ctx.move(to: CGPoint(x: 5.0, y: 9.6))
      ctx.addLine(to: CGPoint(x: 10.6, y: 9.6))
      ctx.strokePath()
      ctx.endTransparencyLayer()
      ctx.restoreGState()

      ctx.setFillColor(NSColor.black.cgColor)
      for dx in [CGFloat(6.1), CGFloat(8.8), CGFloat(11.5)] {
        let rr: CGFloat = (dx == 6.1) ? 0.72 : 0.95
        ctx.fillEllipse(in: CGRect(x: dx - rr, y: 5.95 - rr, width: rr * 2, height: rr * 2))
      }
      return true
    }
    img.isTemplate = true
    img.accessibilityDescription = "额度重置日历"
    return img
  }
  private func statusItemScreenX() -> CGFloat? {
    guard let button = menuItem?.button, let window = button.window else { return nil }
    let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
    return rect.midX
  }
  @objc private func menuPressed(_ sender: Any?) {
    let event = NSApp.currentEvent
    let isContext = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
    let showing = panel.isVisible && !widget.isHiding
    if !isContext {
      if showing {
        ui.showDesktopWindow = false
        position.showDesktopWindow = false
        savePosition()
        widget.dismissPanel(panel, anchorScreenX: statusItemScreenX())
      } else {
        ui.showDesktopWindow = true
        position.showDesktopWindow = true
        savePosition()
        reveal(.main, level: .floating)
      }
      return
    }
    let menu = NSMenu()
    menu.autoenablesItems = false
    menu.delegate = self

    let settingsItem = NSMenuItem(title: "设置", action: #selector(openSettingsFromMenu), keyEquivalent: "")
    settingsItem.target = self
    menu.addItem(settingsItem)

    let showItem = NSMenuItem(title: "显示日历", action: #selector(showCalendarFromMenu), keyEquivalent: "")
    showItem.target = self
    menu.addItem(showItem)

    menu.addItem(.separator())

    let quitItem = NSMenuItem(title: "退出", action: #selector(quitFromMenu), keyEquivalent: "")
    quitItem.target = self
    menu.addItem(quitItem)

    menuItem.menu = menu
    menuItem.button?.performClick(nil)
  }
  func menuDidClose(_ menu: NSMenu) {
    menuItem.menu = nil
  }
  @objc private func openSettingsFromMenu() {
    ui.showDesktopWindow = true
    position.showDesktopWindow = true
    savePosition()
    reveal(.settings, level: .floating)
  }
  @objc private func showCalendarFromMenu() {
    ui.showDesktopWindow = true
    position.showDesktopWindow = true
    savePosition()
    reveal(.main, level: .floating)
  }
  @objc private func quitFromMenu() {
    NSApp.terminate(nil)
  }
  private func reveal(_ page: Page, level: NSWindow.Level = .floating) {
    _ = syncPanelWidth()
    navigate(page)
    repaint()
    if !widget.isHiding { place() }
    widget.presentPanel(panel, level: level, anchorScreenX: statusItemScreenX())
  }
  func settleVisibilityAnimation() {
    widget.settleVisibilityAnimation(on: panel)
  }
  func toggleMenu() {
    navigate(ui.page == .settings ? .main : .settings)
    repaint(true)
  }
  private func targetScreen() -> NSScreen? {
    let screens = NSScreen.screens
    guard let primary = screens.first else { return nil }
    var screen = primary
    if let x = position.x, let y = position.top {
      func distance(_ s: NSScreen) -> CGFloat {
        let r = s.frame
        return hypot(max(r.minX - x, 0, x - r.maxX), max(r.minY - y, 0, y - r.maxY))
      }
      screen = screens.min { distance($0) < distance($1) } ?? primary
    }
    return screen
  }
  @discardableResult
  private func syncPanelWidth() -> Bool {
    guard let screen = targetScreen() else { return false }
    let next = WidgetMetrics.panelWidth(on: screen)
    guard next != ui.panelWidth || position.savedWidth != Double(next) else { return false }
    if position.savedWidth != Double(next) {
      position.adoptCompactWidth(on: screen.visibleFrame, width: next)
      if position.x != nil { savePosition() }
    }
    ui.panelWidth = next
    return true
  }
  private func targetFrame() -> CGRect {
    guard let screen = targetScreen() else { return panel.frame }
    return position.frame(in: screen.visibleFrame, height: ui.span.height, width: ui.panelWidth)
  }
  private func place() {
    let target = targetFrame()
    if panel.frame != target { panel.setFrame(target, display: true) }
  }
  private func changeSpan() {
    ui.span = ui.span.other
    toastTimer?.invalidate()
    ui.message = ""
    if ui.span == .month { ui.viewAnchor = nil }
    let target = targetFrame()
    if ui.span == .month, panel.frame.height < target.height {
      // Pre-expand the transparent panel frame while the glass surface is still 210pt tall
      // so zero WindowServer IPC frame calls run during the 120Hz glide.
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      panel.setFrame(target, display: false)
      CATransaction.commit()
    }
    widget.animateSpan(to: ui, snapshot, geminiSnapshot) { [weak self] in
      guard let self else { return }
      if self.ui.span == .week && self.ui.viewAnchor != nil {
        self.ui.viewAnchor = nil
        self.repaint()
      }
      if !self.panel.dragging { self.place() }
    }
  }
  func finishDrag() {
    position.x = panel.frame.minX
    position.top = panel.frame.maxY
    let widthChanged = syncPanelWidth()
    place()
    position.x = panel.frame.minX
    position.top = panel.frame.maxY
    savePosition()
    if widthChanged { repaint() }
  }
  private func savePosition() {
    if !store.save(position, "position.json") { toast("无法保存位置设置") }
  }
  private func repaint(_ animated: Bool = false) {
    widget.render(ui, snapshot, geminiSnapshot, animate: animated)
  }
  private func navigate(_ page: Page) {
    toastTimer?.invalidate()
    ui.navigate(page)
    if page == .settings { ui.startup = SMAppService.mainApp.status == .enabled }
  }
  func perform(_ action: Action) {
    switch action {
    case .go(let page): navigate(page)
    case .pickDay(let day):
      toastTimer?.invalidate()
      ui.selectDay(day, today: Day(Date()))
    case .provider(let target):
      var changed = false
      if ui.provider != target {
        ui.provider = target
        position.activeProvider = target
        changed = true
      }
      if target == .codex {
        if ui.unreadCodex || position.unreadCodex != false {
          ui.unreadCodex = false
          position.unreadCodex = false
          changed = true
        }
        if let id = snapshot.latestID, position.seenCodexID != id {
          position.seenCodexID = id
          changed = true
        }
      } else {
        if ui.unreadGemini || position.unreadGemini != false {
          ui.unreadGemini = false
          position.unreadGemini = false
          changed = true
        }
        if let id = geminiSnapshot.latestID, position.seenGeminiID != id {
          position.seenGeminiID = id
          changed = true
        }
      }
      if changed { savePosition() }
    case .hideWindow:
      ui.showDesktopWindow = false
      position.showDesktopWindow = false
      savePosition()
      widget.dismissPanel(panel, anchorScreenX: statusItemScreenX())
      return
    case .toggle:
      changeSpan()
      return
    case .records:
      guard ui.toggleRecords(today: Day(Date())) else { return }
      toastTimer?.invalidate()
    case .refresh:
      refresh(true)
      return
    case .lock:
      position.locked.toggle()
      ui.locked = position.locked
      savePosition()
    case .contrast:
      ui.deeper.toggle()
      position.deeper = ui.deeper
      savePosition()
    case .dismiss:
      clearToast()
      return
    case .startup:
      let service = SMAppService.mainApp
      do {
        if service.status == .enabled {
          try service.unregister()
        } else if service.status != .requiresApproval {
          try service.register()
        }
        if service.status == .requiresApproval { toast("请在系统设置的「登录项」中允许启动") }
      } catch { toast("未能更改自启，原有设置已保留") }
      ui.startup = service.status == .enabled
    case .restore:
      let keepLevel =
        panel.isVisible && !widget.isHiding
        ? panel.level : (ui.showDesktopWindow ? desktopLevel : .floating)
      position.x = nil
      position.top = nil
      _ = syncPanelWidth()
      navigate(.main)
      widget.resetPanel(panel)
      place()
      savePosition()
      widget.presentPanel(
        panel, level: keepLevel,
        anchorScreenX: statusItemScreenX())
    case .quit:
      NSApp.terminate(nil)
      return
    }
    repaint(true)
  }
  func clearToast() {
    toastTimer?.invalidate()
    ui.message = ""
    repaint()
  }
  private func toast(_ message: String) {
    ui.message = message
    toastTimer?.invalidate()
    toastTimer = Timer.scheduledTimer(withTimeInterval: 2.6, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.clearToast() }
    }
  }
  @objc private func screenChanged() {
    sizeUpdate?.cancel()
    let next = DispatchWorkItem { [weak self] in
      guard let self, self.widget != nil, !self.panel.dragging else { return }
      let widthChanged = self.syncPanelWidth()
      if !self.widget.animatingSpan || widthChanged {
        if widthChanged { self.widget.cancelSpan() }
        self.place()
      }
      self.repaint()
    }
    sizeUpdate = next
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: next)
  }
  @objc private func timeChanged() { refresh(false) }
  private func nextWakeDate() -> Date {
    min(snapshot.wake, geminiSnapshot.wake).addingTimeInterval(0.05)
  }
  @objc private func wake() {
    let now = Date()
    snapshot = Snapshot(cache, now)
    geminiSnapshot = GeminiSnapshot(geminiCache, now)
    repaint()
    plan(at: min(now.addingTimeInterval(4), nextWakeDate()))
  }
  private func plan(at time: Date) {
    clockTimer?.invalidate()
    let timer = Timer(
      fireAt: time, interval: 0, target: self, selector: #selector(timeChanged), userInfo: nil,
      repeats: false)
    RunLoop.main.add(timer, forMode: .common)
    clockTimer = timer
  }
  private func idTimestamp(_ id: String) -> Int64? {
    id.split(separator: "|", maxSplits: 1).first.flatMap { Int64($0) }
  }
  private func shouldPulseUnread(oldID: String, newID: String) -> Bool {
    guard newID != oldID else { return false }
    if let oldTs = idTimestamp(oldID), let newTs = idTimestamp(newID) {
      // Ignore regressions caused by the latest announcement being withdrawn.
      return newTs >= oldTs
    }
    return true
  }
  private func syncBusy() {
    ui.busy = codexBusy || geminiBusy || forecastBusy || agBackupBusy
  }
  private func updateUnread(for provider: Provider, latestID: String?) {
    guard let latestID else { return }
    let previous = provider == .codex ? position.seenCodexID : position.seenGeminiID
    guard let previous else {
      if provider == .codex { position.seenCodexID = latestID } else { position.seenGeminiID = latestID }
      savePosition()
      return
    }
    guard latestID != previous else { return }
    let isActive = ui.provider == provider
    let shouldMarkRead = isActive || !shouldPulseUnread(oldID: previous, newID: latestID)
    if provider == .codex {
      if shouldMarkRead {
        position.seenCodexID = latestID
        if isActive {
          ui.unreadCodex = false
          position.unreadCodex = false
        }
      } else {
        // Highlight & pulse the inactive provider logo until the user switches to it.
        ui.unreadCodex = true
        position.unreadCodex = true
      }
    } else {
      if shouldMarkRead {
        position.seenGeminiID = latestID
        if isActive {
          ui.unreadGemini = false
          position.unreadGemini = false
        }
      } else {
        ui.unreadGemini = true
        position.unreadGemini = true
      }
    }
    savePosition()
  }
  private func finishManualBatchIfDone() {
    guard !manualCodexPending && !manualGeminiPending && !manualForecastPending
      && !manualAgBackupPending
    else { return }
    let activeError = ui.provider == .codex ? manualCodexError : manualGeminiError
    let anyPrimaryError = manualCodexError ?? manualGeminiError
    let backupFailed = manualBackupFailed
    let backupSucceeded = manualBackupSucceeded
    manualCodexError = nil
    manualGeminiError = nil
    manualBackupFailed = false
    manualBackupSucceeded = false
    if let err = activeError {
      let hasFeed = ui.provider == .codex ? cache.feed != nil : geminiCache.feed != nil
      let suffix = ui.provider == .codex ? "，保留上次提醒" : "，保留上次记录"
      toast(hasFeed ? "\(err)\(suffix)" : err)
    } else if anyPrimaryError != nil {
      toast("已刷新（另一来源更新失败）")
    } else if backupFailed && !backupSucceeded {
      toast("连接失败，保留上次记录")
    } else {
      toast("已刷新")
    }
  }
  private func refresh(_ manual: Bool) {
    let now = Date()
    snapshot = Snapshot(cache, now)
    geminiSnapshot = GeminiSnapshot(geminiCache, now)
    plan(at: nextWakeDate())
    var fetchCodex = !codexBusy && (manual || Beijing.due(now, last: cache.attempt))
    var fetchGemini = !geminiBusy && (manual || Beijing.due(now, last: geminiCache.attempt))
    let needsInitialLastReset =
      cache.forecastLastReset == nil
      && (cache.forecastAttempt.map { now.timeIntervalSince($0) >= 300 } ?? true)
    var fetchForecast =
      !forecastBusy && (manual || Beijing.due(now, last: cache.forecastAttempt) || needsInitialLastReset)
    var fetchAgBackup = !agBackupBusy && (manual || Beijing.due(now, last: geminiCache.backupAttempt))
    if manual {
      if cache.cooldown(now) > 0 { fetchCodex = false }
      if cache.forecastAttempt.map({ Int(rc_cooldown(now.ticks, $0.ticks)) }) ?? 0 > 0 {
        fetchForecast = false
      }
      if geminiCache.cooldown(now) > 0 { fetchGemini = false }
      if geminiCache.backupAttempt.map({ Int(rc_cooldown(now.ticks, $0.ticks)) }) ?? 0 > 0 {
        fetchAgBackup = false
      }
      if !fetchCodex && !fetchGemini && !fetchForecast && !fetchAgBackup {
        if codexBusy || geminiBusy || forecastBusy || agBackupBusy {
          repaint()
          return
        }
        let wait = min(
          cache.cooldown(now) > 0 ? cache.cooldown(now) : .max,
          geminiCache.cooldown(now) > 0 ? geminiCache.cooldown(now) : .max)
        if wait > 0 && wait < .max {
          toast("\(wait) 分钟后可刷新")
        }
        repaint()
        return
      }
    }
    let backupOnlyManual =
      manual && !fetchCodex && !fetchGemini && !codexBusy && !geminiBusy
    if fetchCodex {
      codexBusy = true
      if manual {
        manualCodexPending = true
        manualCodexError = nil
      }
      let request = PublicRequest { [weak self] result in
        DispatchQueue.main.async { self?.received(result, manual: manual) }
      }
      request.start(cache.feed == nil ? nil : cache.tag)
    }
    if fetchForecast {
      forecastBusy = true
      if backupOnlyManual {
        manualForecastPending = true
        manualBackupFailed = false
        manualBackupSucceeded = false
      }
      let request = PublicRequest(forecast: { [weak self] result in
        DispatchQueue.main.async { self?.receivedForecast(result) }
      })
      request.start(nil)
    }
    if fetchGemini {
      geminiBusy = true
      if manual {
        manualGeminiPending = true
        manualGeminiError = nil
      }
      let request = PublicRequest(gemini: { [weak self] result in
        DispatchQueue.main.async { self?.receivedGemini(result, manual: manual) }
      })
      request.start(geminiCache.feed == nil ? nil : geminiCache.tag)
    }
    if fetchAgBackup {
      agBackupBusy = true
      if backupOnlyManual {
        manualAgBackupPending = true
        manualBackupFailed = false
        manualBackupSucceeded = false
      }
      let request = PublicRequest(antigravityBackup: { [weak self] result in
        DispatchQueue.main.async { self?.receivedAntigravityBackup(result) }
      })
      request.start(nil)
    }
    syncBusy()
    repaint()
  }
  private func receivedAntigravityBackup(_ result: (ok: Bool, notice: GeminiNotice?)?) {
    agBackupBusy = false
    syncBusy()
    let now = Date()
    geminiCache.backupAttempt = now
    if let parsed = result {
      geminiCache.backupLatest = parsed.notice
    }
    geminiSnapshot = GeminiSnapshot(geminiCache, now)
    updateUnread(for: .gemini, latestID: geminiSnapshot.latestID)
    let saved = store.save(geminiCache, "gemini.json")
    if manualAgBackupPending {
      manualAgBackupPending = false
      if result != nil && saved { manualBackupSucceeded = true } else { manualBackupFailed = true }
      finishManualBatchIfDone()
    }
    plan(at: nextWakeDate())
    repaint()
  }
  private func receivedForecast(_ result: (ok: Bool, notice: Notice?, lastReset: Notice?)?) {
    forecastBusy = false
    syncBusy()
    let now = Date()
    cache.forecastAttempt = now
    if let parsed = result {
      cache.forecast = parsed.notice
      if let lastReset = parsed.lastReset {
        cache.forecastLastReset = lastReset
      }
    }
    snapshot = Snapshot(cache, now)
    updateUnread(for: .codex, latestID: snapshot.latestID)
    let saved = store.save(cache, "state.json")
    if manualForecastPending {
      manualForecastPending = false
      if result != nil && saved { manualBackupSucceeded = true } else { manualBackupFailed = true }
      finishManualBatchIfDone()
    }
    plan(at: nextWakeDate())
    repaint()
  }
  private func received(_ reply: Reply, manual: Bool) {
    codexBusy = false
    syncBusy()
    let now = Date()
    cache.apply(reply, now)
    snapshot = Snapshot(cache, now)
    updateUnread(for: .codex, latestID: snapshot.latestID)
    if !store.save(cache, "state.json") {
      if manualCodexPending {
        manualCodexPending = false
        manualCodexError = "无法保存缓存，请检查文件权限"
        finishManualBatchIfDone()
      } else {
        toast("无法保存缓存，请检查文件权限")
      }
    } else if manualCodexPending {
      manualCodexPending = false
      manualCodexError = cache.error
      finishManualBatchIfDone()
    } else if manual, let error = cache.error, ui.provider == .codex {
      toast(cache.feed == nil ? error : "\(error)，保留上次提醒")
    }
    plan(at: nextWakeDate())
    repaint()
  }
  private func receivedGemini(_ reply: GeminiReply, manual: Bool) {
    geminiBusy = false
    syncBusy()
    let now = Date()
    geminiCache.apply(reply, now)
    geminiSnapshot = GeminiSnapshot(geminiCache, now)
    updateUnread(for: .gemini, latestID: geminiSnapshot.latestID)
    if !store.save(geminiCache, "gemini.json") {
      if manualGeminiPending {
        manualGeminiPending = false
        manualGeminiError = "无法保存 Antigravity 缓存"
        finishManualBatchIfDone()
      } else {
        toast("无法保存 Antigravity 缓存")
      }
    } else if manualGeminiPending {
      manualGeminiPending = false
      manualGeminiError = geminiCache.error
      finishManualBatchIfDone()
    } else if manual, let error = geminiCache.error, ui.provider == .gemini {
      toast(geminiCache.feed == nil ? error : "\(error)，保留上次记录")
    }
    plan(at: nextWakeDate())
    repaint()
  }
}
