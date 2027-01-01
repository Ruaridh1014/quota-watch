import AppKit
import SwiftUI

// The desktop panel never takes the keyboard focus away from another application.
// Only the title area and secondary click belong to the window. SwiftUI dispatches controls.
final class DesktopPanel: NSPanel {
  weak var calendar: CalendarController?
  private var grabOffset: CGPoint?
  var dragging: Bool { grabOffset != nil }
  private var consumedClick = false
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
    frameRect
  }
  func cancelDrag() {
    if grabOffset != nil {
      grabOffset = nil
      PointingHandTracker.shared.isDragging = false
    }
    consumedClick = false
  }
  override func sendEvent(_ event: NSEvent) {
    guard let calendar else {
      super.sendEvent(event)
      return
    }
    let point = event.locationInWindow
    switch event.type {
    case .rightMouseDown: return
    case .rightMouseUp:
      calendar.toggleMenu()
      return
    case .leftMouseDown:
      consumedClick = false
      if event.modifierFlags.contains(.control) {
        consumedClick = true
        calendar.toggleMenu()
        return
      }
      if calendar.ui.canDrag(x: point.x, fromTop: frame.height - point.y) {
        calendar.settleVisibilityAnimation()
        grabOffset = point
        PointingHandTracker.shared.isDragging = true
        NSCursor.closedHand.set()
        return
      }
    case .leftMouseDragged:
      if consumedClick { return }
      if let offset = grabOffset {
        let pt = convertPoint(toScreen: point)
        setFrameOrigin(CGPoint(x: pt.x - offset.x, y: pt.y - offset.y))
        return
      }
    case .leftMouseUp:
      if consumedClick {
        consumedClick = false
        return
      }
      if grabOffset != nil {
        grabOffset = nil
        calendar.finishDrag()
        PointingHandTracker.shared.isDragging = false
        return
      }
    case .mouseMoved, .cursorUpdate:
      super.sendEvent(event)
      if grabOffset == nil {
        PointingHandTracker.shared.applyCurrent(force: event.type == .cursorUpdate)
      }
      return
    case .mouseExited:
      super.sendEvent(event)
      if !NSPointInRect(NSEvent.mouseLocation, frame) {
        PointingHandTracker.shared.clearAll()
      }
      return
    default: break
    }
    super.sendEvent(event)
  }
}

struct HostedCalendar: View {
  let model: CalendarModel
  var body: some View { CalendarRoot(model: model).toggleStyle(.switch) }
}
final class CalendarHost: NSHostingView<HostedCalendar> {
  override var isOpaque: Bool { false }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// Glossy curved bubble Liquid Glass (_variant = 11) with smoked dark tints for strong contrast
// over both pale and dark wallpapers, while preserving optical refraction.
// Guarded by selector lookup so unsupported OS builds fall back cleanly to public `.clear`.
enum CalendarGlass {
  static let corner: CGFloat = 27
  static let tintAlpha: CGFloat = 0.38
  static let extraTintAlpha: CGFloat = 0.56
  static let normalShade: CGFloat = 0.34
  static let extraShade: CGFloat = 0.54
  static let clearVariant = 11
  static let regularVariant = 1
  static let specularRimOpacity: Float = 0.24
  static func applyVariant(_ value: Int, to view: NSView) {
    let setter = NSSelectorFromString("set_variant:")
    if view.responds(to: setter) {
      view.setValue(value, forKey: "_variant")
    }
  }
  static func currentVariant(of view: NSView) -> Int? {
    guard view.responds(to: NSSelectorFromString("_variant")) else { return nil }
    return (view.value(forKey: "_variant") as? NSNumber)?.intValue
  }
  // Dial back the bright top/bottom specular rim layer ("@3") built by NSGlassEffectView
  // while preserving the curved bubble refraction and silhouette. Safe no-op if renamed.
  @MainActor static func findSpecularRim(in view: NSView) -> CALayer? {
    guard let root = view.layer else { return nil }
    func walk(_ layer: CALayer) -> CALayer? {
      if layer.name == "@3" { return layer }
      for sub in layer.sublayers ?? [] {
        if let found = walk(sub) { return found }
      }
      return nil
    }
    return walk(root)
  }
  @MainActor static func applySpecularRimOpacity(_ opacity: Float, to layer: CALayer) {
    guard layer.opacity != opacity else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.opacity = opacity
    CATransaction.commit()
  }
}

// A flipped container pins the calendar's top edge during expand/collapse so
// AppKit window resizing never fights SwiftUI's top-aligned layout.
final class CalendarContainer: NSView {
  override var isFlipped: Bool { true }
  override var isOpaque: Bool { false }
  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.masksToBounds = false
  }
  required init?(coder: NSCoder) { fatalError("CalendarContainer is built programmatically") }
}

final class CalendarSurface: NSView {
  private struct AppearanceKey: Equatable {
    let deeper: Bool
    let reduceTransparency: Bool
    let increaseContrast: Bool
    let reduceMotion: Bool
  }
  let glass: NSView
  let host: CalendarHost
  private(set) var dimming: NSView?
  private var lastAccessible = false
  private var lastAppearanceKey: AppearanceKey?
  private weak var rimLayer: CALayer?
  private var visibilityToken = 0
  private(set) var isHiding = false
  private var restingOrigin: CGPoint?
  private var panelTracking: NSTrackingArea?
  override var isOpaque: Bool { false }

  init(rect: NSRect, host: CalendarHost) {
    self.host = host
    if #available(macOS 26.0, *) {
      let effect = NSGlassEffectView(frame: rect)
      effect.style = .clear
      effect.cornerRadius = CalendarGlass.corner
      effect.tintColor = NSColor.black.withAlphaComponent(CalendarGlass.tintAlpha)
      CalendarGlass.applyVariant(CalendarGlass.clearVariant, to: effect)
      glass = effect
    } else {
      let effect = NSVisualEffectView(frame: rect)
      effect.material = .hudWindow
      effect.state = .active
      effect.blendingMode = .behindWindow
      effect.wantsLayer = true
      effect.layer?.cornerRadius = CalendarGlass.corner
      effect.layer?.cornerCurve = .continuous
      effect.layer?.masksToBounds = true
      glass = effect
    }
    glass.autoresizingMask = [.width, .height]
    host.autoresizingMask = [.width, .height]
    super.init(frame: rect)
    wantsLayer = true
    addSubview(glass)
    // Keep SwiftUI content as a crisp sibling above the optical glass lens so
    // text, icons, and calendar dots never get distorted or vibrancy-washed.
    addSubview(host)
  }
  required init?(coder: NSCoder) { fatalError("CalendarSurface is built programmatically") }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    rimLayer = nil
    refreshRim()
    DispatchQueue.main.async { [weak self] in self?.refreshRim() }
  }
  override func layout() {
    super.layout()
    refreshRim()
  }
  override func updateTrackingAreas() {
    if let panelTracking { removeTrackingArea(panelTracking) }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
      owner: self, userInfo: nil)
    addTrackingArea(area)
    panelTracking = area
    super.updateTrackingAreas()
  }
  override func mouseExited(with event: NSEvent) {
    if let window, !NSPointInRect(NSEvent.mouseLocation, window.frame) {
      PointingHandTracker.shared.clearAll()
    }
    super.mouseExited(with: event)
  }
  private func refreshRim() {
    guard #available(macOS 26.0, *), glass is NSGlassEffectView else { return }
    let target: Float = lastAccessible ? 1.0 : CalendarGlass.specularRimOpacity
    if let cached = rimLayer, cached.superlayer != nil {
      CalendarGlass.applySpecularRimOpacity(target, to: cached)
      return
    }
    if let found = CalendarGlass.findSpecularRim(in: glass) {
      rimLayer = found
      CalendarGlass.applySpecularRimOpacity(target, to: found)
    }
  }

  private func menuAnchorTransform(
    anchorScreenX: CGFloat?, panelFrame: NSRect, scaleX: CGFloat, scaleY: CGFloat, lift: CGFloat
  ) -> CATransform3D {
    guard let layer else { return CATransform3DIdentity }
    let rawX = anchorScreenX.map { $0 - panelFrame.minX } ?? bounds.midX
    let clampedX = min(bounds.width * 0.88, max(bounds.width * 0.12, rawX))
    // AppKit layer-backed views use anchorPoint (0,0) rather than (0.5,0.5), and
    // layer.transform operates in the superlayer's coordinate space (CalendarContainer is flipped).
    let parentFlipped = layer.superlayer?.isGeometryFlipped ?? superview?.isFlipped ?? false
    let topY: CGFloat = parentFlipped ? 0 : bounds.height
    let topSign: CGFloat = parentFlipped ? -1 : 1
    let dx = clampedX - bounds.width * layer.anchorPoint.x
    let dy = topY - bounds.height * layer.anchorPoint.y
    var t = CATransform3DIdentity
    t = CATransform3DTranslate(t, dx, dy + topSign * lift, 0)
    t = CATransform3DScale(t, scaleX, scaleY, 1)
    t = CATransform3DTranslate(t, -dx, -dy, 0)
    return t
  }

  func settleVisibilityAnimation(on panel: NSPanel) {
    guard restingOrigin != nil || isHiding else { return }
    visibilityToken += 1
    isHiding = false
    restingOrigin = nil
    layer?.removeAnimation(forKey: "visibility")
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer?.transform = CATransform3DIdentity
    CATransaction.commit()
    NSAnimationContext.runAnimationGroup { ctx in
      ctx.duration = 0
      panel.animator().alphaValue = 1
    }
  }

  func resetPresentation(on panel: NSPanel) {
    (panel as? DesktopPanel)?.cancelDrag()
    visibilityToken += 1
    isHiding = false
    layer?.removeAllAnimations()
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer?.transform = CATransform3DIdentity
    CATransaction.commit()
    if let origin = restingOrigin {
      NSAnimationContext.runAnimationGroup { ctx in
        ctx.duration = 0
        panel.animator().setFrameOrigin(origin)
        panel.animator().alphaValue = 1
      }
      restingOrigin = nil
    } else {
      panel.alphaValue = 1
    }
  }

  func present(on panel: NSPanel, level: NSWindow.Level, anchorScreenX: CGFloat?) {
    visibilityToken += 1
    let wasHiding = isHiding
    let wasHidden = !panel.isVisible || wasHiding
    isHiding = false
    panel.level = level
    refreshRim()
    guard let layer, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
      resetPresentation(on: panel)
      panel.orderFrontRegardless()
      return
    }
    let targetOrigin = restingOrigin ?? panel.frame.origin
    restingOrigin = targetOrigin
    guard wasHidden else {
      panel.orderFrontRegardless()
      if panel.alphaValue < 1 || panel.frame.origin != targetOrigin {
        NSAnimationContext.runAnimationGroup { ctx in
          ctx.duration = 0.16
          ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.30, 1.0)
          panel.animator().alphaValue = 1
          panel.animator().setFrame(NSRect(origin: targetOrigin, size: panel.frame.size), display: false)
        }
      }
      return
    }
    let fromTransform: CATransform3D =
      wasHiding
      ? (layer.presentation()?.transform ?? layer.transform)
      : menuAnchorTransform(
        anchorScreenX: anchorScreenX, panelFrame: panel.frame, scaleX: 0.84, scaleY: 0.78, lift: 0)
    layer.removeAllAnimations()
    if !wasHiding {
      NSAnimationContext.runAnimationGroup { ctx in
        ctx.duration = 0
        panel.animator().setFrameOrigin(CGPoint(x: targetOrigin.x, y: targetOrigin.y + 10))
        panel.animator().alphaValue = 0
      }
    }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.transform = fromTransform
    CATransaction.commit()
    panel.orderFrontRegardless()
    // Ensure SDF specular rim layer is softened right as the window becomes visible.
    refreshRim()

    let spring = CASpringAnimation(keyPath: "transform")
    spring.fromValue = fromTransform
    spring.toValue = CATransform3DIdentity
    spring.mass = 0.82
    spring.stiffness = 380
    spring.damping = 34
    spring.initialVelocity = 0
    spring.duration = min(0.38, spring.settlingDuration)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.transform = CATransform3DIdentity
    CATransaction.commit()
    layer.add(spring, forKey: "visibility")

    let token = visibilityToken
    NSAnimationContext.runAnimationGroup({ ctx in
      ctx.duration = 0.24
      ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.30, 1.0)
      panel.animator().alphaValue = 1
      panel.animator().setFrame(NSRect(origin: targetOrigin, size: panel.frame.size), display: false)
    }, completionHandler: { [weak self] in
      MainActor.assumeIsolated {
        guard let self, self.visibilityToken == token else { return }
        self.restingOrigin = nil
      }
    })
  }

  func dismiss(
    from panel: NSPanel, anchorScreenX: CGFloat?, completion: (@MainActor () -> Void)? = nil
  ) {
    (panel as? DesktopPanel)?.cancelDrag()
    PointingHandTracker.shared.clearAll()
    guard panel.isVisible else {
      resetPresentation(on: panel)
      completion?()
      return
    }
    visibilityToken += 1
    let token = visibilityToken
    guard let layer, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
      resetPresentation(on: panel)
      panel.orderOut(nil)
      completion?()
      return
    }
    let originalOrigin = restingOrigin ?? panel.frame.origin
    restingOrigin = originalOrigin
    isHiding = true
    let endTransform = menuAnchorTransform(
      anchorScreenX: anchorScreenX, panelFrame: panel.frame, scaleX: 0.26, scaleY: 0.20, lift: 0)
    let fromTransform = layer.presentation()?.transform ?? layer.transform
    layer.removeAllAnimations()

    let anim = CABasicAnimation(keyPath: "transform")
    anim.fromValue = fromTransform
    anim.toValue = endTransform
    anim.duration = 0.25
    anim.timingFunction = CAMediaTimingFunction(controlPoints: 0.42, 0.0, 0.82, 0.24)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.transform = endTransform
    CATransaction.commit()
    layer.add(anim, forKey: "visibility")

    NSAnimationContext.runAnimationGroup({ ctx in
      ctx.duration = 0.23
      ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.46, 0.0, 0.86, 0.36)
      panel.animator().alphaValue = 0
      panel.animator().setFrame(
        NSRect(origin: CGPoint(x: originalOrigin.x, y: originalOrigin.y + 18), size: panel.frame.size),
        display: false)
    }, completionHandler: { [weak self] in
      MainActor.assumeIsolated {
        guard let self, self.visibilityToken == token else { return }
        self.isHiding = false
        panel.orderOut(nil)
        self.layer?.removeAllAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.layer?.transform = CATransform3DIdentity
        CATransaction.commit()
        panel.setFrameOrigin(originalOrigin)
        self.restingOrigin = nil
        panel.alphaValue = 1
        completion?()
      }
    })
  }

  func apply(deeper: Bool, reduceTransparency: Bool, increaseContrast: Bool, reduceMotion: Bool) {
    let key = AppearanceKey(
      deeper: deeper, reduceTransparency: reduceTransparency,
      increaseContrast: increaseContrast, reduceMotion: reduceMotion)
    if key == lastAppearanceKey {
      refreshRim()
      return
    }
    lastAppearanceKey = key
    let accessible = reduceTransparency || increaseContrast
    lastAccessible = accessible
    let theme: NSAppearance.Name? = accessible ? nil : .darkAqua
    if glass.appearance?.name != theme {
      glass.appearance = theme.flatMap { NSAppearance(named: $0) }
    }
    if host.appearance?.name != theme {
      host.appearance = theme.flatMap { NSAppearance(named: $0) }
    }
    if glass.alphaValue != 1 { glass.alphaValue = 1 }

    if #available(macOS 26.0, *), let effect = glass as? NSGlassEffectView {
      let targetTintAlpha = deeper ? CalendarGlass.extraTintAlpha : CalendarGlass.tintAlpha
      let tint: NSColor? =
        accessible ? nil : NSColor.black.withAlphaComponent(targetTintAlpha)
      if effect.tintColor != tint { effect.tintColor = tint }
      if let current = CalendarGlass.currentVariant(of: effect) {
        let targetVariant = accessible ? CalendarGlass.regularVariant : CalendarGlass.clearVariant
        if current != targetVariant {
          CalendarGlass.applyVariant(targetVariant, to: effect)
        }
      } else {
        let style: NSGlassEffectView.Style = accessible ? .regular : .clear
        if effect.style != style { effect.style = style }
      }
      if #available(macOS 27.0, *), effect.effectIsInteractive == reduceMotion {
        effect.effectIsInteractive = !reduceMotion
      }
    }
    refreshRim()
    DispatchQueue.main.async { [weak self] in self?.refreshRim() }
    if increaseContrast && !reduceTransparency {
      dimming?.removeFromSuperview()
      dimming = nil
      return
    }
    if dimming == nil {
      let view = NSView(frame: bounds)
      view.autoresizingMask = [.width, .height]
      view.wantsLayer = true
      view.layer?.cornerRadius = CalendarGlass.corner
      view.layer?.cornerCurve = .continuous
      view.layer?.masksToBounds = true
      addSubview(view, positioned: .below, relativeTo: glass)
      dimming = view
    }
    let color =
      reduceTransparency
      ? NSColor.windowBackgroundColor
      : NSColor.black.withAlphaComponent(
        deeper ? CalendarGlass.extraShade : CalendarGlass.normalShade)
    if let layer = dimming?.layer, layer.backgroundColor != color.cgColor {
      layer.backgroundColor = color.cgColor
    }
  }
  func update(deeper: Bool) {
    let system = NSWorkspace.shared
    apply(
      deeper: deeper, reduceTransparency: system.accessibilityDisplayShouldReduceTransparency,
      increaseContrast: system.accessibilityDisplayShouldIncreaseContrast,
      reduceMotion: system.accessibilityDisplayShouldReduceMotion)
  }
}

@MainActor
final class CalendarModel: ObservableObject {
  struct Display {
    let state: ScreenState
    let data: Snapshot
    let gemini: GeminiSnapshot
  }
  @Published private(set) var display: Display
  // Single clock (0 = week 210pt, 1 = month 322pt) drives both AppKit surface height
  // and SwiftUI row morphing in lockstep so expand/collapse never jitters or clips.
  @Published private(set) var expansion: CGFloat
  @Published private(set) var gridSpan: Span
  @Published private(set) var animatingSpan = false
  private weak var surface: CalendarSurface?
  private var spanTimer: Timer?
  private var spanStart: CFTimeInterval = 0
  private var spanFrom: CGFloat = 0
  private var spanTo: CGFloat = 0
  private var spanDuration: TimeInterval = 0.25
  private var spanCompletion: (() -> Void)?
  private var lastAppliedHeight: CGFloat = -1
  private var lastAppliedWidth: CGFloat = -1
  weak var controller: CalendarController?
  var currentHeight: CGFloat {
    CGFloat(Span.week.height) + CGFloat(Span.month.height - Span.week.height) * expansion
  }
  var currentWidth: CGFloat { CGFloat(display.state.panelWidth) }

  init(_ state: ScreenState, _ data: Snapshot, _ gemini: GeminiSnapshot = GeminiSnapshot(GeminiCache(), Date())) {
    display = Display(state: state, data: data, gemini: gemini)
    expansion = state.span == .month ? 1 : 0
    gridSpan = state.span
  }
  var isHiding: Bool { surface?.isHiding ?? false }
  func settleVisibilityAnimation(on panel: NSPanel) {
    surface?.settleVisibilityAnimation(on: panel)
  }
  func cancelSpan() {
    guard animatingSpan || spanTimer != nil else { return }
    spanTimer?.invalidate()
    spanTimer = nil
    spanCompletion = nil
    animatingSpan = false
    let target: CGFloat = display.state.span == .month ? 1 : 0
    var tx = Transaction(animation: nil)
    tx.disablesAnimations = true
    withTransaction(tx) {
      gridSpan = display.state.span
      expansion = target
    }
    applySurfaceHeight(currentHeight, force: true)
  }
  func resetPanel(_ panel: NSPanel) {
    cancelSpan()
    surface?.resetPresentation(on: panel)
  }
  func presentPanel(_ panel: NSPanel, level: NSWindow.Level, anchorScreenX: CGFloat?) {
    surface?.present(on: panel, level: level, anchorScreenX: anchorScreenX)
  }
  func dismissPanel(
    _ panel: NSPanel, anchorScreenX: CGFloat?, completion: (@MainActor () -> Void)? = nil
  ) {
    cancelSpan()
    surface?.dismiss(from: panel, anchorScreenX: anchorScreenX, completion: completion)
  }
  func send(_ action: Action) { controller?.perform(action) }

  func render(
    _ state: ScreenState, _ data: Snapshot, _ gemini: GeminiSnapshot? = nil, animate: Bool = false
  ) {
    surface?.update(deeper: state.deeper)
    let nextGemini = gemini ?? display.gemini
    let moving = animate && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    if !animatingSpan && (state.span != display.state.span || state.panelWidth != display.state.panelWidth) {
      expansion = state.span == .month ? 1 : 0
      gridSpan = state.span
      var tx = Transaction(animation: nil)
      tx.disablesAnimations = true
      withTransaction(tx) { display = Display(state: state, data: data, gemini: nextGemini) }
      applySurfaceHeight(currentHeight, force: true)
      return
    }
    var transaction = Transaction(
      animation: moving ? .spring(response: 0.28, dampingFraction: 0.88, blendDuration: 0.08) : nil)
    transaction.disablesAnimations = !moving
    withTransaction(transaction) {
      display = Display(state: state, data: data, gemini: nextGemini)
    }
  }

  func animateSpan(
    to state: ScreenState, _ data: Snapshot, _ gemini: GeminiSnapshot? = nil,
    completion: @escaping @MainActor () -> Void
  ) {
    surface?.update(deeper: state.deeper)
    let nextGemini = gemini ?? display.gemini
    spanTimer?.invalidate()
    spanTimer = nil
    spanCompletion = nil
    let target: CGFloat = state.span == .month ? 1 : 0
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
      animatingSpan = false
      var transaction = Transaction(animation: nil)
      transaction.disablesAnimations = true
      withTransaction(transaction) {
        display = Display(state: state, data: data, gemini: nextGemini)
        gridSpan = state.span
        expansion = target
      }
      applySurfaceHeight(currentHeight, force: true)
      completion()
      return
    }
    // Keep the month grid mounted throughout both expand and collapse so rows glide
    // smoothly into place instead of popping in/out.
    spanFrom = expansion
    spanTo = target
    spanStart = CACurrentMediaTime()
    spanDuration = state.span == .month ? 0.30 : 0.25
    spanCompletion = completion
    animatingSpan = true
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      display = Display(state: state, data: data, gemini: nextGemini)
      gridSpan = .month
    }
    let fps = min(120, max(60, surface?.window?.screen?.maximumFramesPerSecond ?? 60))
    let timer = Timer(timeInterval: 1.0 / Double(fps), repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.stepSpan() }
    }
    RunLoop.main.add(timer, forMode: .common)
    spanTimer = timer
  }

  private func stepSpan() {
    let raw = min(1.0, max(0.0, (CACurrentMediaTime() - spanStart) / spanDuration))
    // Critically-damped quartic ease-out (zero overshoot, whisper-soft landing).
    let inv = 1.0 - raw
    let eased = 1.0 - inv * inv * inv * inv
    let value = spanFrom + (spanTo - spanFrom) * CGFloat(eased)
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) { expansion = value }
    applySurfaceHeight(currentHeight)
    if raw >= 1.0 {
      spanTimer?.invalidate()
      spanTimer = nil
      let done = spanCompletion
      spanCompletion = nil
      animatingSpan = false
      withTransaction(transaction) {
        expansion = spanTo
        gridSpan = display.state.span
      }
      applySurfaceHeight(currentHeight, force: true)
      done?()
    }
  }

  private func applySurfaceHeight(_ height: CGFloat, force: Bool = false) {
    guard let surface else { return }
    let roundedH = height.rounded(.toNearestOrAwayFromZero)
    let w = currentWidth
    if !force && roundedH == lastAppliedHeight && w == lastAppliedWidth { return }
    lastAppliedHeight = roundedH
    lastAppliedWidth = w
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    surface.frame = NSRect(x: 0, y: 0, width: w, height: roundedH)
    surface.layoutSubtreeIfNeeded()
    CATransaction.commit()
  }

  func makeContainer() -> CalendarContainer {
    let surface = makeSurface()
    let container = CalendarContainer(frame: surface.bounds)
    container.addSubview(surface)
    return container
  }

  func makeSurface() -> CalendarSurface {
    let rect = NSRect(x: 0, y: 0, width: currentWidth, height: currentHeight)
    let host = CalendarHost(rootView: HostedCalendar(model: self))
    host.sizingOptions = []
    host.frame = rect
    host.autoresizingMask = [.width, .height]
    let result = CalendarSurface(rect: rect, host: host)
    result.update(deeper: display.state.deeper)
    surface = result
    return result
  }
}
