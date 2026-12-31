import AppKit
import ServiceManagement

@MainActor
final class CalendarController: NSObject, NSApplicationDelegate {
  let store = Storage()
  var position = Position()
  var cache = Cache()
  var geminiCache = GeminiCache()
  var ui = ScreenState()
  var snapshot = Snapshot(Cache(), Date())
  var geminiSnapshot = GeminiSnapshot(GeminiCache(), Date())
  private var geminiBusy = false
  private var codexBusy = false
  private var manualCodexPending = false
  private var manualGeminiPending = false
  private var manualCodexError: String?
  private var manualGeminiError: String?
  private var panel: DesktopPanel!
  private var widget: CalendarModel!
  private var menuItem: NSStatusItem!
  private var clockTimer, toastTimer, peekTimer: Timer?
  private var sizeUpdate: DispatchWorkItem?
  private let desktopLevel = NSWindow.Level(
    rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

  func applicationDidFinishLaunching(_ notification: Notification) {
    position = store.read("position.json") ?? Position()
    ui.locked = position.locked
    ui.deeper = position.deeper ?? false
    ui.provider = position.activeProvider ?? .codex
    ui.showGeminiLimits = position.showGeminiLimits ?? false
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
    if position.seenGeminiID == nil, let id = geminiSnapshot.latestID(includeLimits: ui.showGeminiLimits) {
      position.seenGeminiID = id
      initializedSeen = true
    }
    if initializedSeen { savePosition() }
    panel = DesktopPanel(
      contentRect: box(0, 0, CGFloat(Span.width), CGFloat(Span.week.height)),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    panel.title = "AI 额度重置日历"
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
    widget = CalendarModel(ui, snapshot, geminiSnapshot)
    widget.controller = self
    panel.contentView = widget.makeContainer()
    if let screen = targetScreen(), position.savedWidth != Double(Span.width) {
      position.adoptCompactWidth(on: screen.visibleFrame)
      if position.x != nil { savePosition() }
    }
    place()
    menuItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let button = menuItem.button {
      let icon = NSImage(systemSymbolName: "calendar", accessibilityDescription: "AI 额度重置日历")
      icon?.isTemplate = true
      button.image = icon
      button.toolTip = "AI 额度重置日历"
      button.setAccessibilityLabel("AI 额度重置日历")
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
      panel.orderFrontRegardless()
      peek()
    } else {
      panel.orderOut(nil)
    }
    refresh(false)
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    if panel != nil && ui.showDesktopWindow { reveal(.main) }
    return false
  }
  func applicationWillTerminate(_ notification: Notification) {
    clockTimer?.invalidate()
    peekTimer?.invalidate()
    toastTimer?.invalidate()
    if let menuItem { NSStatusBar.system.removeStatusItem(menuItem) }
  }
  @objc private func menuPressed(_ sender: Any?) {
    let event = NSApp.currentEvent
    let settings = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
    if !ui.showDesktopWindow && panel.isVisible && !settings {
      peekTimer?.invalidate()
      peekTimer = nil
      panel.orderOut(nil)
      return
    }
    reveal(settings ? .settings : .main)
  }
  private func reveal(_ page: Page) {
    navigate(page)
    peek()
    repaint()
  }
  func toggleMenu() {
    navigate(ui.page == .settings ? .main : .settings)
    if peekTimer != nil { peek() }
    repaint(true)
  }
  private func peek() {
    peekTimer?.invalidate()
    panel.level = .floating
    panel.orderFrontRegardless()
    peekTimer = Timer.scheduledTimer(withTimeInterval: 12, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        self.peekTimer = nil
        if self.ui.showDesktopWindow {
          self.panel.level = self.desktopLevel
          self.panel.orderFrontRegardless()
        } else {
          self.panel.orderOut(nil)
        }
      }
    }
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
  private func targetFrame() -> CGRect {
    guard let screen = targetScreen() else { return panel.frame }
    return position.frame(in: screen.visibleFrame, height: ui.span.height)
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
      guard let self, !self.panel.dragging else { return }
      if self.ui.span == .week && self.ui.viewAnchor != nil {
        self.ui.viewAnchor = nil
        self.repaint()
      }
      self.place()
    }
  }
  func finishDrag() {
    position.x = panel.frame.minX
    position.top = panel.frame.maxY
    place()
    position.x = panel.frame.minX
    position.top = panel.frame.maxY
    savePosition()
    repaint()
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
    if peekTimer != nil { peek() }
    switch action {
    case .go(let page): navigate(page)
    case .pickDay(let day):
      toastTimer?.invalidate()
      ui.selectDay(day, today: Day(Date()))
    case .provider(let target):
      if ui.provider != target {
        ui.provider = target
        position.activeProvider = target
      }
      if target == .codex {
        ui.unreadCodex = false
        position.unreadCodex = false
        if let id = snapshot.latestID { position.seenCodexID = id }
      } else {
        ui.unreadGemini = false
        position.unreadGemini = false
        if let id = geminiSnapshot.latestID(includeLimits: ui.showGeminiLimits) {
          position.seenGeminiID = id
        }
      }
      savePosition()
    case .geminiLimits:
      ui.showGeminiLimits.toggle()
      position.showGeminiLimits = ui.showGeminiLimits
      if ui.provider == .gemini, let id = geminiSnapshot.latestID(includeLimits: ui.showGeminiLimits) {
        position.seenGeminiID = id
        ui.unreadGemini = false
        position.unreadGemini = false
      }
      savePosition()
    case .desktopWindow:
      ui.showDesktopWindow.toggle()
      position.showDesktopWindow = ui.showDesktopWindow
      savePosition()
      if ui.showDesktopWindow {
        panel.level = desktopLevel
        panel.orderFrontRegardless()
      } else {
        peekTimer?.invalidate()
        peekTimer = nil
        panel.orderOut(nil)
      }
    case .hideWindow:
      ui.showDesktopWindow = false
      position.showDesktopWindow = false
      savePosition()
      peekTimer?.invalidate()
      peekTimer = nil
      panel.orderOut(nil)
      return
    case .toggle:
      changeSpan()
      return
    case .records: navigate(.history(Day(Date())))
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
      position.x = nil
      position.top = nil
      navigate(.main)
      place()
      savePosition()
      peek()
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
      self.place()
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
  private func updateUnread(for provider: Provider, latestID: String?) {
    guard let latestID else { return }
    if provider == .codex {
      if position.seenCodexID == nil {
        position.seenCodexID = latestID
        savePosition()
        return
      }
      let previous = position.seenCodexID!
      guard latestID != previous else { return }
      if ui.provider == .codex || !shouldPulseUnread(oldID: previous, newID: latestID) {
        position.seenCodexID = latestID
        if ui.provider == .codex {
          ui.unreadCodex = false
          position.unreadCodex = false
        }
      } else {
        // Highlight & pulse the inactive provider logo until the user switches to it.
        ui.unreadCodex = true
        position.unreadCodex = true
      }
    } else {
      if position.seenGeminiID == nil {
        position.seenGeminiID = latestID
        savePosition()
        return
      }
      let previous = position.seenGeminiID!
      guard latestID != previous else { return }
      if ui.provider == .gemini || !shouldPulseUnread(oldID: previous, newID: latestID) {
        position.seenGeminiID = latestID
        if ui.provider == .gemini {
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
    guard !manualCodexPending && !manualGeminiPending else { return }
    let activeError = ui.provider == .codex ? manualCodexError : manualGeminiError
    let anyError = manualCodexError ?? manualGeminiError
    manualCodexError = nil
    manualGeminiError = nil
    if let err = activeError {
      let hasFeed = ui.provider == .codex ? cache.feed != nil : geminiCache.feed != nil
      let suffix = ui.provider == .codex ? "，保留上次提醒" : "，保留上次记录"
      toast(hasFeed ? "\(err)\(suffix)" : err)
    } else if anyError != nil {
      toast("已刷新（另一来源更新失败）")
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
    if manual {
      if cache.cooldown(now) > 0 { fetchCodex = false }
      if geminiCache.cooldown(now) > 0 { fetchGemini = false }
      if !fetchCodex && !fetchGemini {
        if codexBusy || geminiBusy {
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
    ui.busy = codexBusy || geminiBusy
    repaint()
  }
  private func received(_ reply: Reply, manual: Bool) {
    codexBusy = false
    ui.busy = codexBusy || geminiBusy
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
    ui.busy = codexBusy || geminiBusy
    let now = Date()
    geminiCache.apply(reply, now)
    geminiSnapshot = GeminiSnapshot(geminiCache, now)
    updateUnread(
      for: .gemini,
      latestID: geminiSnapshot.latestID(includeLimits: ui.showGeminiLimits))
    if !store.save(geminiCache, "gemini.json") {
      if manualGeminiPending {
        manualGeminiPending = false
        manualGeminiError = "无法保存 Gemini 缓存"
        finishManualBatchIfDone()
      } else {
        toast("无法保存 Gemini 缓存")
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
