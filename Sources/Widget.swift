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
        grabOffset = point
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
        NSCursor.arrow.set()
        return
      }
    default: break
    }
    super.sendEvent(event)
  }
}

enum CalendarMotion {
  static let resizeDuration: TimeInterval = 0.24
}

struct HostedCalendar: View {
  let model: CalendarModel
  var body: some View { CalendarRoot(model: model).toggleStyle(.switch) }
}
final class CalendarHost: NSHostingView<HostedCalendar> {
  override var isOpaque: Bool { false }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// Glossy curved bubble Liquid Glass (_variant = 11) with a light black tint (0.22).
// Guarded by selector lookup so unsupported OS builds fall back cleanly to public `.clear`.
enum CalendarGlass {
  static let corner: CGFloat = 27
  static let tintAlpha: CGFloat = 0.22
  static let normalShade: CGFloat = 0.18
  static let extraShade: CGFloat = 0.36
  static let clearVariant = 11
  static let regularVariant = 1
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
}

// A flipped container pins the calendar's top edge during expand/collapse so
// AppKit window resizing never fights SwiftUI's top-aligned layout.
final class CalendarContainer: NSView {
  override var isFlipped: Bool { true }
  override var isOpaque: Bool { false }
}

final class CalendarSurface: NSView {
  let glass: NSView
  let host: CalendarHost
  private(set) var dimming: NSView?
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
    addSubview(glass)
    // Keep SwiftUI content as a crisp sibling above the optical glass lens so
    // text, icons, and calendar dots never get distorted or vibrancy-washed.
    addSubview(host)
  }
  required init?(coder: NSCoder) { fatalError("CalendarSurface is built programmatically") }

  func apply(deeper: Bool, reduceTransparency: Bool, increaseContrast: Bool, reduceMotion: Bool) {
    let accessible = reduceTransparency || increaseContrast
    let theme: NSAppearance.Name? = accessible ? nil : .darkAqua
    if glass.appearance?.name != theme {
      glass.appearance = theme.flatMap { NSAppearance(named: $0) }
    }
    if host.appearance?.name != theme {
      host.appearance = theme.flatMap { NSAppearance(named: $0) }
    }
    if glass.alphaValue != 1 { glass.alphaValue = 1 }

    if #available(macOS 26.0, *), let effect = glass as? NSGlassEffectView {
      let tint: NSColor? =
        accessible ? nil : NSColor.black.withAlphaComponent(CalendarGlass.tintAlpha)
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
  private var spanDuration: TimeInterval = CalendarMotion.resizeDuration
  private var spanCompletion: (() -> Void)?
  weak var controller: CalendarController?
  var currentHeight: CGFloat {
    CGFloat(Span.week.height) + CGFloat(Span.month.height - Span.week.height) * expansion
  }

  init(_ state: ScreenState, _ data: Snapshot, _ gemini: GeminiSnapshot = GeminiSnapshot(GeminiCache(), Date())) {
    display = Display(state: state, data: data, gemini: gemini)
    expansion = state.span == .month ? 1 : 0
    gridSpan = state.span
  }
  func send(_ action: Action) { controller?.perform(action) }

  func render(
    _ state: ScreenState, _ data: Snapshot, _ gemini: GeminiSnapshot? = nil, animate: Bool = false
  ) {
    surface?.update(deeper: state.deeper)
    let nextGemini = gemini ?? display.gemini
    let moving = animate && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    if !animatingSpan && state.span != display.state.span {
      expansion = state.span == .month ? 1 : 0
      gridSpan = state.span
      applySurfaceHeight(currentHeight)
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
      applySurfaceHeight(currentHeight)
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
    let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.stepSpan() }
    }
    RunLoop.main.add(timer, forMode: .common)
    spanTimer = timer
  }

  private func stepSpan() {
    let raw = min(1.0, max(0.0, (CACurrentMediaTime() - spanStart) / spanDuration))
    // Critically-damped quintic ease-out (zero overshoot, whisper-soft landing).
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
      applySurfaceHeight(currentHeight)
      done?()
    }
  }

  private func applySurfaceHeight(_ height: CGFloat) {
    guard let surface else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    surface.frame = NSRect(x: 0, y: 0, width: CGFloat(Span.width), height: height.rounded(.toNearestOrAwayFromZero))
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
    let rect = NSRect(x: 0, y: 0, width: CGFloat(Span.width), height: currentHeight)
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
