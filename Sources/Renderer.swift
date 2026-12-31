import SwiftUI

enum Accent {
  // Quiet-luxury Liquid Glass palette with tuned contrast over pale clouds, orange, and dark scenes:
  // pearl white primary ink, subtle frost-white secondary ink, obsidian contrast ink,
  // glacial blue for Codex, champagne gold for Codex reset cards, soft iris-violet for Gemini.
  static func label(_ scheme: ColorScheme) -> Color {
    scheme == .dark
      ? Color(red: 0.975, green: 0.98, blue: 0.992) : Color(red: 0.06, green: 0.085, blue: 0.13)
  }
  static func subtle(_ scheme: ColorScheme) -> Color {
    label(scheme).opacity(scheme == .dark ? 0.80 : 0.66)
  }
  static func legibilityShadow(_ scheme: ColorScheme) -> Color {
    scheme == .dark ? Color.black.opacity(0.22) : Color.clear
  }
  static let pearl = Color(red: 0.955, green: 0.968, blue: 0.99)
  static let sky = Color(red: 0.54, green: 0.80, blue: 1.0)
  static let gemini = Color(red: 0.76, green: 0.69, blue: 1.0)
  static let geminiDeep = Color(red: 0.36, green: 0.27, blue: 0.64)
  static let ink = Color(red: 0.06, green: 0.088, blue: 0.14)
  static let blue = Color(red: 0.16, green: 0.29, blue: 0.46)
  static let gold = Color(red: 0.58, green: 0.42, blue: 0.14)
  static let sun = Color(red: 0.97, green: 0.80, blue: 0.42)
  static let coral = Color(red: 0.96, green: 0.64, blue: 0.60)
  static let destructive = Color(red: 0.68, green: 0.16, blue: 0.15)
}

private struct PointingHandEnabledKey: EnvironmentKey {
  static let defaultValue = true
}
extension EnvironmentValues {
  var pointingHandEnabled: Bool {
    get { self[PointingHandEnabledKey.self] }
    set { self[PointingHandEnabledKey.self] = newValue }
  }
}

// Native macOS pointing-hand cursor region that works inside non-activating NSPanels
// without intercepting clicks or SwiftUI hover tracking.
private final class PointingHandNSView: NSView {
  private var tracking: NSTrackingArea?
  private var inside = false
  var active = true {
    didSet {
      guard oldValue != active else { return }
      window?.invalidateCursorRects(for: self)
    }
  }
  override var isOpaque: Bool { false }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
  override func resetCursorRects() {
    discardCursorRects()
    if active { addCursorRect(bounds, cursor: .pointingHand) }
  }
  override func updateTrackingAreas() {
    if let tracking { removeTrackingArea(tracking) }
    let area = NSTrackingArea(
      rect: bounds,
      options: [.cursorUpdate, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
      owner: self, userInfo: nil)
    addTrackingArea(area)
    tracking = area
    super.updateTrackingAreas()
  }
  override func cursorUpdate(with event: NSEvent) {
    if active { NSCursor.pointingHand.set() } else { super.cursorUpdate(with: event) }
  }
  override func mouseEntered(with event: NSEvent) {
    inside = true
    if active { NSCursor.pointingHand.set() }
  }
  override func mouseExited(with event: NSEvent) {
    inside = false
    if active { NSCursor.arrow.set() }
  }
  override func viewWillMove(toWindow newWindow: NSWindow?) {
    if newWindow == nil && inside {
      inside = false
      NSCursor.arrow.set()
    }
    super.viewWillMove(toWindow: newWindow)
  }
}

private struct PointingHandRepresentable: NSViewRepresentable {
  var active: Bool
  func makeNSView(context: Context) -> NSView {
    let view = PointingHandNSView()
    view.active = active
    return view
  }
  func updateNSView(_ nsView: NSView, context: Context) {
    (nsView as? PointingHandNSView)?.active = active
  }
}

struct PointingHandCursor: View {
  @Environment(\.pointingHandEnabled) var hostEnabled
  var active = true
  var body: some View {
    if hostEnabled && active {
      PointingHandRepresentable(active: true)
    }
  }
}

// Disable native macOS 26 `.glassEffect()` during offline SwiftUI ImageRenderer checks.
private struct NativeGlassEnabledKey: EnvironmentKey {
  static let defaultValue = true
}
extension EnvironmentValues {
  var nativeGlassEnabled: Bool {
    get { self[NativeGlassEnabledKey.self] }
    set { self[NativeGlassEnabledKey.self] = newValue }
  }
}

struct GlassGroup<Content: View>: View {
  let spacing: CGFloat
  @ViewBuilder let content: () -> Content
  @Environment(\.nativeGlassEnabled) var nativeGlass
  var body: some View {
    if #available(macOS 26.0, *), nativeGlass {
      GlassEffectContainer(spacing: spacing) { content() }
    } else {
      content()
    }
  }
}

private struct NativeGlassSurface<S: InsettableShape>: ViewModifier {
  let shape: S
  let tint: Color?
  let interactive: Bool
  let fallbackFill: Color
  let fallbackStroke: Color
  let fallbackLineWidth: CGFloat
  @Environment(\.nativeGlassEnabled) var nativeGlass
  @Environment(\.colorScheme) var scheme
  func body(content: Content) -> some View {
    if #available(macOS 26.0, *), nativeGlass {
      let base: Glass = .clear
      let tinted: Glass = tint.map { base.tint($0) } ?? base
      let spec: Glass = interactive ? tinted.interactive() : tinted
      content
        .glassEffect(spec, in: shape)
    } else {
      let dark = scheme == .dark
      let sheenTop = Color.white.opacity(dark ? 0.30 : 0.62)
      let sheenBot = Color.white.opacity(dark ? 0.14 : 0.24)
      content
        .background(shape.fill(fallbackFill))
        .overlay(
          shape.strokeBorder(
            LinearGradient(
              colors: [sheenTop, fallbackStroke, sheenBot],
              startPoint: .top, endPoint: .bottom),
            lineWidth: fallbackLineWidth
          ).allowsHitTesting(false)
        )
    }
  }
}
extension View {
  func nativeGlass<S: InsettableShape>(
    in shape: S,
    tint: Color? = nil,
    interactive: Bool = false,
    fallbackFill: Color = .clear,
    fallbackStroke: Color = .white.opacity(0.22),
    fallbackLineWidth: CGFloat = 0.6
  ) -> some View {
    modifier(
      NativeGlassSurface(
        shape: shape, tint: tint, interactive: interactive,
        fallbackFill: fallbackFill, fallbackStroke: fallbackStroke,
        fallbackLineWidth: fallbackLineWidth))
  }
}

// Subtle physical press feedback for glass buttons; honors Reduce Motion and avoids fighting native interactive glass.
private struct GlassPressStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) var still
  @Environment(\.isEnabled) var enabled
  @Environment(\.nativeGlassEnabled) var nativeGlass
  func makeBody(configuration: Configuration) -> some View {
    let useNative: Bool = {
      if #available(macOS 26.0, *) { return nativeGlass }
      return false
    }()
    configuration.label
      .scaleEffect(configuration.isPressed && !still && !useNative ? 0.955 : 1)
      .opacity(configuration.isPressed && !useNative ? 0.84 : 1)
      .overlay(PointingHandCursor(active: enabled))
      .animation(
        still || useNative ? nil : .spring(response: 0.20, dampingFraction: 0.76),
        value: configuration.isPressed)
  }
}

// Glass chip hover/fill modifier using real macOS 26+ Liquid Glass on filled pills.
private struct ControlFace: ViewModifier {
  let filled: Bool
  let radius: CGFloat
  private typealias HoverState = SwiftUI.State<Bool>
  @HoverState private var hover: Bool = false
  @Environment(\.accessibilityReduceMotion) var still
  @Environment(\.colorScheme) var scheme
  @Environment(\.nativeGlassEnabled) var nativeGlass
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    let dark = scheme == .dark
    let fallbackFill: Color =
      dark
      ? Color.white.opacity(hover ? 0.26 : filled ? 0.16 : 0)
      : Color.primary.opacity(hover ? 0.16 : filled ? 0.09 : 0)
    let fallbackStroke = (dark ? Color.white : Color.primary).opacity(hover ? 0.34 : 0.20)
    if #available(macOS 26.0, *), nativeGlass, filled {
      content.contentShape(Rectangle())
        .glassEffect(
          .clear.tint(Color.white.opacity(hover ? (dark ? 0.18 : 0.22) : (dark ? 0.06 : 0.10))).interactive(),
          in: shape)
        .onHover { hover = $0 }
        .animation(still ? nil : .easeOut(duration: 0.13), value: hover)
    } else if #available(macOS 26.0, *), nativeGlass, hover {
      content.contentShape(Rectangle())
        .glassEffect(.clear.tint(Color.white.opacity(dark ? 0.10 : 0.14)).interactive(), in: shape)
        .onHover { hover = $0 }
        .animation(still ? nil : .easeOut(duration: 0.13), value: hover)
    } else {
      content.contentShape(Rectangle())
        .background(shape.fill(fallbackFill))
        .overlay {
          if filled || hover {
            shape.strokeBorder(
              LinearGradient(
                colors: [
                  (dark ? Color.white : Color.primary).opacity(hover ? 0.42 : 0.30),
                  fallbackStroke,
                  (dark ? Color.white : Color.primary).opacity(hover ? 0.28 : 0.16),
                ],
                startPoint: .top, endPoint: .bottom),
              lineWidth: 0.65
            ).allowsHitTesting(false)
          }
        }
        .onHover { hover = $0 }
        .animation(still ? nil : .easeOut(duration: 0.13), value: hover)
    }
  }
}
extension View {
  func controlFace(filled: Bool = false, radius: CGFloat = 13) -> some View {
    modifier(ControlFace(filled: filled, radius: radius))
  }
}

struct Marker: View {
  @Environment(\.colorScheme) var scheme
  let provider: Provider
  var secondary = false
  var inverse = false
  var size: CGFloat = 6.5
  init(auto: Bool, inverse: Bool = false, size: CGFloat = 6.5) {
    self.provider = .codex
    self.secondary = !auto
    self.inverse = inverse
    self.size = size
  }
  init(provider: Provider, secondary: Bool = false, inverse: Bool = false, size: CGFloat = 6.5) {
    self.provider = provider
    self.secondary = secondary
    self.inverse = inverse
    self.size = size
  }
  var body: some View {
    let color: Color = {
      if provider == .codex {
        if secondary { return scheme == .dark || inverse ? Accent.sun : Accent.gold }
        return inverse ? Accent.ink : (scheme == .dark ? Accent.sky : Accent.blue)
      } else {
        return inverse ? Accent.geminiDeep : (scheme == .dark ? Accent.gemini : Accent.geminiDeep)
      }
    }()
    BrandMark(
      provider: provider,
      color: color,
      size: provider == .codex ? size : size + 0.6,
      outlined: provider == .gemini && secondary,
      lineWidth: provider == .codex ? max(0.85, size * 0.13) : max(0.95, size * 0.14)
    )
    .shadow(
      color: (scheme == .dark ? Color.black : Color.white).opacity(inverse ? 0 : 0.45),
      radius: 0.85, y: 0.35
    )
    .accessibilityHidden(true)
  }
}

struct CalendarRoot: View {
  @ObservedObject var model: CalendarModel
  @Environment(\.accessibilityReduceMotion) var still
  @Environment(\.colorScheme) var appearance
  var ui: ScreenState { model.display.state }
  var data: Snapshot { model.display.data }
  var gemini: GeminiSnapshot { model.display.gemini }
  var grid: Grid { Grid(ui.page, data.today, ui.span, viewAnchor: ui.viewAnchor) }
  var compact: Bool { ui.span == .week }
  var textColor: Color { Accent.label(appearance) }
  var accent: Color {
    if ui.provider == .gemini { return appearance == .dark ? Accent.gemini : Accent.geminiDeep }
    return appearance == .dark ? Accent.sky : Accent.blue
  }
  var warning: Color { appearance == .dark ? Accent.coral : Accent.destructive }
  var panelW: CGFloat { CGFloat(ui.panelWidth) }
  var contentW: CGFloat { max(200, panelW - 28) }
  var cellW: CGFloat { contentW / 7.0 }
  var body: some View {
    ZStack(alignment: .top) {
      VStack(spacing: 0) {
        Color.clear.frame(height: 4)
        header.frame(width: contentW, height: 38)
        switch ui.page {
        case .settings: settings.transition(swap)
        case .exit: confirmExit.transition(swap)
        case .main, .browse, .history:
          navigation.frame(width: contentW, height: 32)
          weekdays.frame(width: contentW, height: 20)
          days
          Color.clear.frame(height: 6)
          footer.frame(width: contentW, height: 78).transition(swap)
        }
      }
      .foregroundStyle(textColor)
      .shadow(color: Accent.legibilityShadow(appearance), radius: 1.0, x: 0, y: 0.4)
      .font(.system(size: 13, weight: .regular))
      .lineLimit(1)
      .frame(width: panelW, height: model.currentHeight, alignment: .top)
      .environment(\.controlActiveState, .key)
      .tint(accent)
      .buttonStyle(GlassPressStyle())
      .overlay(alignment: .bottom) {
        if !ui.message.isEmpty {
          Button {
            model.send(.dismiss)
          } label: {
            Text(ui.message).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white)
              .lineLimit(2).minimumScaleFactor(0.9).frame(width: max(180, contentW - 16), height: 34)
          }
          .buttonStyle(GlassPressStyle())
          .nativeGlass(
            in: Capsule(),
            tint: Accent.ink.opacity(0.68),
            interactive: true,
            fallbackFill: Accent.ink.opacity(0.92),
            fallbackStroke: .white.opacity(0.22),
            fallbackLineWidth: 0.75)
          .padding(.bottom, 10).transition(swap)
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .clipped()
  }
  var swap: AnyTransition {
    still ? .identity : .opacity.combined(with: .scale(scale: 0.965, anchor: .center))
  }
  @ViewBuilder var header: some View {
    if ui.showsSwitcher {
      HStack(spacing: 0) {
        ProviderSwitcher(
          active: ui.provider,
          unreadCodex: ui.unreadCodex,
          unreadGemini: ui.unreadGemini
        ) { target in
          model.send(.provider(target))
        }
        Text(headerTitle)
          .font(.system(size: 12.5, weight: .medium))
          .tracking(-0.2)
          .monospacedDigit()
          .minimumScaleFactor(0.76)
          .padding(.leading, 5)
        Spacer(minLength: 3)
        GlassGroup(spacing: 4) {
          HStack(spacing: 4) {
            Button {
              model.send(.records)
            } label: {
              Text("记录")
                .font(.system(size: 11, weight: .medium))
                .frame(width: 36, height: 24)
                .controlFace(filled: true, radius: 12)
            }
            icon("ellipsis", "日历设置", .go(.settings), fill: true, circle: true, size: 24)
            icon("minus", "隐藏日历", .hideWindow, fill: true, circle: true, size: 24)
          }
        }
      }
    } else {
      HStack(spacing: 0) {
        icon("chevron.left", "返回", .go(ui.page.back), fill: true, circle: true, size: 24)
        Spacer()
        Text(pageTitle)
          .font(.system(size: 14.5, weight: .medium))
          .tracking(-0.1)
          .monospacedDigit()
        Spacer()
        icon("xmark", "关闭", .go(.main), fill: true, circle: true, size: 24)
      }
    }
  }
  var headerTitle: String {
    if case .history(let d) = ui.page { return "\(d.short)记录" }
    return "额度重置日历"
  }
  var pageTitle: String {
    switch ui.page {
    case .history(let d): return "\(d.short)记录"
    case .settings: return "日历设置"
    case .exit: return "退出日历"
    default: return "额度重置日历"
    }
  }
  func icon(
    _ name: String, _ label: String, _ action: Action?, fill: Bool = false, circle: Bool = false,
    size: CGFloat = 26
  ) -> some View {
    Button {
      if let action { model.send(action) }
    } label: {
      Image(systemName: name)
        .font(.system(size: name == "ellipsis" ? 13 : 11.5, weight: .semibold))
        .frame(width: size, height: size)
        .controlFace(filled: fill, radius: circle ? size / 2 : 12)
    }
    .accessibilityLabel(Text(label))
    .disabled(action == nil).opacity(action == nil ? 0.36 : 1)
  }
  var navigation: some View {
    HStack(spacing: 0) {
      Text(grid.title)
        .font(.system(size: 13.5, weight: .medium))
        .tracking(-0.1)
        .monospacedDigit()
        .minimumScaleFactor(0.84)
        .frame(minWidth: 88, alignment: .leading)
        .animation(still ? nil : .easeInOut(duration: 0.18), value: grid.title)
      Spacer().frame(width: contentW >= 290 ? 10 : 0)
      GlassGroup(spacing: 5) {
        HStack(spacing: 5) {
          Button {
            model.send(.toggle)
          } label: {
            HStack(spacing: 2.5) {
              Text(compact ? "展开" : "收起").font(.system(size: 11.5, weight: .medium))
              Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .bold))
                .rotationEffect(.degrees(Double(model.expansion) * 180)).accessibilityHidden(true)
            }.frame(width: 49, height: 24).controlFace(filled: true, radius: 12)
          }
          Button {
            model.send(.go(.main))
          } label: {
            Text("今天").font(.system(size: 11.5, weight: .medium))
              .frame(width: 40, height: 24)
              .controlFace(filled: true, radius: 12)
          }
        }
      }
      Spacer(minLength: 4)
      GlassGroup(spacing: 1) {
        HStack(spacing: 1) {
          icon("chevron.left", compact ? "上一周" : "上一月", grid.shift(-1), circle: true, size: 23)
          icon("chevron.right", compact ? "下一周" : "下一月", grid.shift(1), circle: true, size: 23)
        }
      }
    }
  }
  var weekdays: some View {
    HStack(spacing: 0) {
      ForEach(0..<7, id: \.self) { col in
        Text(grid.weekdayLabels[col])
          .frame(width: cellW)
          .font(.system(size: 11.5, weight: .medium))
      }
    }.foregroundStyle(Accent.subtle(appearance))
  }
  func dayMarkers(for d: Day) -> (first: Bool, second: Bool) {
    if ui.provider == .codex {
      let entry = data.days[d]
      return (entry?.auto != nil, entry?.card != nil)
    } else {
      let entry = gemini.days[d]
      return (entry?.reset != nil, false)
    }
  }
  var days: some View {
    let p = model.expansion
    let areaHeight = max(CGFloat(Span.week.gridHeight), model.currentHeight - 178)
    let g = Grid(ui.page, data.today, model.gridSpan, viewAnchor: ui.viewAnchor)
    if model.gridSpan == .week && !model.animatingSpan {
      let h = CGFloat(g.top(1) - g.top(0))
      return AnyView(
        HStack(spacing: 0) {
          ForEach(0..<7, id: \.self) { col in
            if let d = g.day(col) {
              let marks = dayMarkers(for: d)
              DayButton(
                day: d, cellWidth: cellW, height: h, week: true, today: d == data.today,
                selected: ui.page == .history(d), outside: false,
                provider: ui.provider, primary: marks.first, secondary: marks.second
              ) {
                model.send(.pickDay(d))
              }
            } else {
              Color.clear.frame(width: cellW, height: h)
            }
          }
        }.frame(width: contentW, height: areaHeight, alignment: .top))
    }
    let focus = ui.page.focus ?? data.today
    let offset = focus.key - g.start.key
    let focusRow = (0..<g.rows * 7).contains(offset) ? offset / 7 : 0
    let focusTop = CGFloat(g.top(focusRow) - g.top(0))
    let focusBaseH = CGFloat(g.top(focusRow + 1) - g.top(focusRow))
    let fullWeekH = CGFloat(Span.week.gridHeight)
    let focusDeltaH = (fullWeekH - focusBaseH) * (1 - p)
    let nonFocusOpacity = Double(pow(p, 1.35))
    return AnyView(
      ZStack(alignment: .top) {
        ForEach(0..<g.rows, id: \.self) { row in
          let rowTop = CGFloat(g.top(row) - g.top(0))
          let isFocus = row == focusRow
          let rowH = isFocus ? (focusBaseH + focusDeltaH) : CGFloat(g.top(row + 1) - g.top(row))
          let y = rowTop - focusTop * (1 - p) + (row > focusRow ? focusDeltaH : 0)
          HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { col in
              if let d = g.day(row * 7 + col) {
                let marks = dayMarkers(for: d)
                DayButton(
                  day: d, cellWidth: cellW, height: rowH, week: false, today: d == data.today,
                  selected: ui.page == .history(d),
                  outside: d.month != g.anchor.month && (!isFocus || p > 0.35),
                  provider: ui.provider, primary: marks.first, secondary: marks.second,
                  numberSize: isFocus ? (15.5 - 2.0 * p) : nil
                ) {
                  model.send(.pickDay(d))
                }
              } else {
                Color.clear.frame(width: cellW, height: rowH)
              }
            }
          }
          .opacity(isFocus ? 1 : nonFocusOpacity)
          .offset(y: y)
        }
      }
      .frame(width: contentW, height: areaHeight, alignment: .top)
      .clipped()
    )
  }
}

struct DayButton: View {
  @Environment(\.colorScheme) var scheme
  @Environment(\.accessibilityReduceMotion) var still
  private typealias HoverState = SwiftUI.State<Bool>
  @HoverState private var hover: Bool = false
  let day: Day
  var cellWidth: CGFloat = 35
  let height: CGFloat
  let week, today, selected, outside: Bool
  let provider: Provider
  let primary, secondary: Bool
  var numberSize: CGFloat? = nil
  let pick: () -> Void
  var label: String {
    let base = "\(day.year)年\(day.short)" + (today ? " 今天" : "")
    if provider == .codex {
      return base + (primary ? " Codex自动重置" : "") + (secondary ? " Codex发重置卡" : "")
    }
    return base + (primary ? " Antigravity自动重置" : "")
  }
  var body: some View {
    // Unified single-circle geometry for hover, selected, and today states (no wide ovals or double rings).
    let compactRow = !week && height < 26
    let diameter = min(29, compactRow ? height : height - 1)
    let dark = scheme == .dark
    let fillColor: Color = {
      if today {
        return dark ? Accent.pearl.opacity(hover ? 1 : 0.94) : Accent.blue.opacity(hover ? 1 : 0.92)
      }
      if selected {
        return (dark ? Color.white : Color.primary).opacity(hover ? 0.30 : 0.22)
      }
      if hover {
        return (dark ? Color.white : Color.primary).opacity(0.14)
      }
      return .clear
    }()
    let strokeColor: Color = {
      if today {
        return selected ? (dark ? Accent.ink.opacity(0.45) : Color.white.opacity(0.75)) : .clear
      }
      if selected {
        return dark ? Accent.pearl.opacity(0.88) : Accent.blue.opacity(0.85)
      }
      if hover {
        return (dark ? Color.white : Color.primary).opacity(0.24)
      }
      return .clear
    }()
    let strokeWidth: CGFloat = selected ? 1.25 : 0.7

    return Button(action: pick) {
      ZStack {
        Circle()
          .fill(fillColor)
          .overlay(Circle().strokeBorder(strokeColor, lineWidth: strokeWidth))
          .shadow(
            color: today && dark ? .black.opacity(0.14) : .clear,
            radius: 2, y: 0.8
          )
          .frame(width: diameter, height: diameter)
          .animation(still ? nil : .easeOut(duration: 0.13), value: hover)
          .animation(still ? nil : .spring(response: 0.24, dampingFraction: 0.84), value: selected)
        Text(String(day.day))
          .font(
            .system(
              size: numberSize ?? (week ? 15.5 : 13.5),
              weight: today || selected ? .semibold : .regular)
          )
          .monospacedDigit()
          .foregroundStyle(
            today
              ? (dark ? Accent.ink : .white)
              : Accent.label(scheme).opacity(outside && !selected ? 0.62 : 1)
          )
          .shadow(color: today ? .clear : Accent.legibilityShadow(scheme), radius: 0.9, y: 0.4)
          .offset(y: compactRow ? -2.2 : -2.8)
        HStack(spacing: 2.5) {
          if primary {
            Marker(
              provider: provider, secondary: false, inverse: today,
              size: week ? 6.6 : (compactRow ? 5.2 : 5.8))
          }
          if secondary {
            Marker(
              provider: provider, secondary: true, inverse: today,
              size: week ? 6.4 : (compactRow ? 5.0 : 5.6))
          }
        }.offset(y: week ? 7.6 : (compactRow ? 6.2 : 6.8))
      }
      .frame(width: cellWidth, height: height)
      .contentShape(Rectangle())
      .onHover { hover = $0 }
    }
    .accessibilityLabel(Text(label))
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}
