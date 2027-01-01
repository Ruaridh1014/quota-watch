import AppKit
import CoreGraphics
import Foundation

enum WidgetMetrics {
  // Exact macOS desktop Medium widget logical width: 2 × 164pt Small + 16pt gap.
  static let fallbackWidth = 344
  static let minWidth = 260
  static let maxWidth = 460
  static let desktopWidgetLayer = Int(CGWindowLevelForKey(.desktopIconWindow)) + 2

  private static func shadowPad(for side: CGFloat) -> CGFloat {
    min(12, max(6, (side * 8.0 / 180.0).rounded()))
  }

  static func clamp(_ width: Int, screenWidth: CGFloat, live: Bool) -> Int {
    guard screenWidth > 0 else { return max(minWidth, min(maxWidth, width)) }
    let share: CGFloat = live ? 0.42 : 0.30
    let cap = max(minWidth, Int((screenWidth * share).rounded()))
    return max(minWidth, min(maxWidth, min(width, cap)))
  }

  /// Compute Medium desktop widget width (2 × Small + horizontal gap) from live window rects
  /// in global top-left CG coordinates belonging to the target screen.
  static func widgetWidth(from windowRects: [CGRect], on screenCGRect: CGRect, visibleWidth: CGFloat) -> Int {
    let onScreen = windowRects.filter { r in
      r.width >= 100 && r.height >= 100 && r.width <= 500 && r.height <= 500
        && screenCGRect.contains(CGPoint(x: r.midX, y: r.midY))
    }

    // 1. Two adjacent Small desktop widgets on the same row: exact span minus outer shadow pads.
    let smalls = onScreen.filter { r in
      let ratio = r.width / max(1, r.height)
      return (120...260).contains(r.width) && (120...260).contains(r.height)
        && (0.85...1.18).contains(ratio)
    }.sorted { abs($0.minY - $1.minY) > 12 ? $0.minY < $1.minY : $0.minX < $1.minX }

    for i in 0..<smalls.count {
      for j in (i + 1)..<smalls.count {
        let a = smalls[i]
        let b = smalls[j]
        guard abs(a.minY - b.minY) <= 12 else { continue }
        let gap = b.minX - a.maxX
        guard (-4...48).contains(gap) else { continue }
        let pad = shadowPad(for: min(a.width, b.width))
        let measured = Int(((b.maxX - a.minX) - 2 * pad).rounded())
        if (minWidth...maxWidth).contains(measured) {
          return clamp(measured, screenWidth: visibleWidth, live: true)
        }
      }
    }

    // 2. A Medium or Large desktop widget already placed on this screen.
    for r in onScreen {
      let isMedium = r.width > r.height * 1.5 && (260...480).contains(r.width)
      let isLarge = abs(r.width - r.height) <= 30 && (260...480).contains(r.width)
      if isMedium || isLarge {
        let padSide = isMedium ? r.height : min(r.width, r.height) * 0.5
        let pad = shadowPad(for: padSide)
        let measured = Int((r.width - 2 * pad).rounded())
        if (minWidth...maxWidth).contains(measured) {
          return clamp(measured, screenWidth: visibleWidth, live: true)
        }
      }
    }

    // 3. A single Small desktop widget: mirror 2 × Small + gap.
    if let s = smalls.first {
      let pad = shadowPad(for: s.width)
      let smallVisible = s.width - 2 * pad
      let measured = Int((smallVisible * 2 + pad * 2).rounded())
      if (minWidth...maxWidth).contains(measured) {
        return clamp(measured, screenWidth: visibleWidth, live: true)
      }
    }

    // 4. Fallback scaled cleanly to the current screen's logical width.
    return clamp(fallbackWidth, screenWidth: visibleWidth, live: false)
  }

  static func panelWidth(on screen: NSScreen?) -> Int {
    guard let screen else { return fallbackWidth }
    let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
    let cgScreen = CGRect(
      x: screen.frame.minX,
      y: primaryHeight - screen.frame.maxY,
      width: screen.frame.width,
      height: screen.frame.height
    )
    var rects = [CGRect]()
    if let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] {
      for info in list {
        guard let layer = info[kCGWindowLayer as String] as? Int, layer == desktopWidgetLayer,
          let dict = info[kCGWindowBounds as String] as? NSDictionary,
          let rect = CGRect(dictionaryRepresentation: dict)
        else { continue }
        rects.append(rect)
      }
    }
    return widgetWidth(from: rects, on: cgScreen, visibleWidth: screen.visibleFrame.width)
  }
}

// The C interface borrows buffers synchronously. Keep Apple's Date encoding on disk.
extension Date {
  var ticks: Int64 {
    let ms = (timeIntervalSince1970 * 1000).rounded()
    return Int64(exactly: ms) ?? Int64.min + 1
  }
  init(ticks: Int64) { self.init(timeIntervalSince1970: Double(ticks) / 1000) }
}
enum Beijing {
  static func time(_ date: Date) -> String {
    let value = Int(rc_minute(date.ticks))
    return String(format: "%02d:%02d", value / 60, value % 60)
  }
  static func next(_ date: Date) -> Date { Date(ticks: rc_next(date.ticks)) }
  static func due(_ date: Date, last: Date?) -> Bool {
    rc_due(date.ticks, last?.ticks ?? .min) != 0
  }
  static func isValidDate(_ date: Date) -> Bool {
    (-62_135_625_600...253_402_300_800).contains(date.timeIntervalSince1970)
  }
  static func parse(_ text: String) -> Date? {
    guard text.utf8.count >= 20, text.utf8.count < 50,
      text.last == "Z" || text.dropFirst(19).contains(where: { $0 == "+" || $0 == "-" })
    else { return nil }
    return try? Date.ISO8601FormatStyle(includingFractionalSeconds: text.contains(".")).parse(text)
  }
}

/// A civil date at UTC+8. Use integer day offsets so the system time zone never affects navigation.
struct Day: Hashable, Comparable {
  let key: Int
  var midnight: Date { Date(ticks: rc_midnight(Int64(key))) }
  var day: Int { Int(rc_parts(Int64(key)).day) }
  var month: Int { Int(rc_parts(Int64(key)).month) }
  var year: Int { Int(rc_parts(Int64(key)).year) }
  var valid: Bool { (1...9999).contains(year) }
  var short: String { "\(month)月\(day)日" }
  func adding(_ days: Int) -> Day { Day(key: key + days) }
  init(key: Int) { self.key = key }
  init(_ date: Date) { key = Int(rc_day(date.ticks)) }
  init?(_ text: String) {
    let p = text.split(separator: "-", omittingEmptySubsequences: false)
    guard p.count == 3, p[0].count == 4, p[1].count == 2, p[2].count == 2,
      let y = Int32(p[0]), let m = Int32(p[1]), let d = Int32(p[2])
    else { return nil }
    let raw = rc_key(y, m, d)
    guard raw != .min else { return nil }
    key = Int(raw)
  }
  static func < (lhs: Day, rhs: Day) -> Bool { lhs.key < rhs.key }
}

enum Span {
  case week, month
  var other: Span { self == .week ? .month : .week }
  static let width = WidgetMetrics.fallbackWidth
  var height: Int { self == .week ? 210 : 322 }
  var gridHeight: Int { height - 178 }
}
enum Page: Hashable {
  case main
  case browse(Day)
  case history(Day)
  case settings, exit
  var focus: Day? {
    switch self {
    case .browse(let d), .history(let d): return d
    default: return nil
    }
  }
  var back: Page {
    switch self {
    case .exit: return .settings
    case .history(let d): return .browse(d)
    default: return .main
    }
  }
}
enum Provider: String, Codable, Hashable {
  case codex, gemini
  var title: String { self == .codex ? "Codex" : "Antigravity" }
  var other: Provider { self == .codex ? .gemini : .codex }
}

enum Action: Hashable {
  case go(Page)
  case pickDay(Day)
  case provider(Provider)
  case toggle, records, refresh, lock, startup, restore, quit, contrast, dismiss
  case hideWindow
}
struct Grid {
  static let allWeekdays = ["一", "二", "三", "四", "五", "六", "日"]
  let span: Span
  let anchor, start: Day
  let rows: Int
  let firstWeekday: Int
  init(_ page: Page, _ today: Day, _ span: Span, viewAnchor: Day? = nil) {
    self.span = span
    let focus = (span == .month ? (viewAnchor ?? page.focus) : page.focus) ?? today
    // Shift the column cycle so "today" always lands in slot 1 (second column from the left).
    let todayWd = Int(rc_parts(Int64(today.key)).weekday)
    let firstWd = (todayWd + 6) % 7
    firstWeekday = firstWd
    let base = rc_grid(Int64(focus.key), span == .week ? 0 : 1)
    let anchorDay = Day(key: Int(base.anchor))
    anchor = anchorDay
    let anchorWd = Int(rc_parts(Int64(anchorDay.key)).weekday)
    let lead = (anchorWd - firstWd + 7) % 7
    start = anchorDay.adding(-lead)
    if span == .week {
      rows = 1
    } else {
      let nextMonth = Day(key: Int(rc_shift(Int64(anchorDay.key), 1, 1)))
      rows = max(5, (nextMonth.key - start.key + 6) / 7)
    }
  }
  var weekdayLabels: [String] {
    (0..<7).map { Self.allWeekdays[(firstWeekday + $0) % 7] }
  }
  var title: String {
    let end = start.adding(6)
    if span == .week && start.month != end.month {
      return "\(start.month)/\(start.day) – \(end.month)/\(end.day)"
    }
    return "\(anchor.year)年\(anchor.month)月"
  }
  func shift(_ sign: Int) -> Action? {
    let day = Day(key: Int(rc_shift(Int64(anchor.key), span == .week ? 0 : 1, Int32(sign))))
    return day.valid ? .go(.browse(day)) : nil
  }
  func top(_ row: Int) -> Int { 89 + row * span.gridHeight / rows }
  func day(_ index: Int) -> Day? {
    guard (0..<rows * 7).contains(index) else { return nil }
    let d = start.adding(index)
    return d.valid ? d : nil
  }
}

struct ScreenState {
  static let contentInset: Int = 28
  static let inlineLabelMinContentWidth: Int = 286
  var provider: Provider = .codex
  var page: Page = .main
  var span: Span = .week
  // Preserves the displayed month when inspecting an adjacent-month gray day in month view.
  var viewAnchor: Day? = nil
  var busy = false
  var panelWidth: Int = Span.width
  var locked = false
  var startup = false
  var deeper = false
  var showDesktopWindow = false
  var unreadCodex = false
  var unreadGemini = false
  var message = ""
  var isHome: Bool {
    switch page {
    case .main, .browse: return true
    default: return false
    }
  }
  var showsSwitcher: Bool {
    switch page {
    case .settings, .exit: return false
    default: return true
    }
  }
  func isUnread(_ target: Provider) -> Bool {
    target == .codex ? unreadCodex : unreadGemini
  }
  func canDrag(x: CGFloat, fromTop y: CGFloat) -> Bool {
    guard !locked, (0..<42).contains(y) else { return false }
    let w = CGFloat(panelWidth)
    // Left side holds the switcher (expands inline with active brand name when width permits);
    // rightmost ~108pt holds "记录", "…" and "隐藏" (or ~48pt for "×" on settings/exit).
    let leftBound: CGFloat = {
      guard showsSwitcher else { return 48 }
      guard panelWidth - Self.contentInset >= Self.inlineLabelMinContentWidth else { return 68 }
      return provider == .codex ? 112 : 138
    }()
    let rightBound: CGFloat = showsSwitcher ? 108 : 48
    return (leftBound..<(w - rightBound)).contains(x)
  }
  mutating func navigate(_ next: Page) {
    page = next
    viewAnchor = nil
    message = ""
  }
  @discardableResult
  mutating func toggleRecords(today: Day) -> Bool {
    switch page {
    case .main:
      navigate(.history(today))
      return true
    case .browse(let d) where d == today:
      navigate(.history(today))
      return true
    case .history(let d) where d == today:
      navigate(.main)
      return true
    default:
      return false
    }
  }
  mutating func selectDay(_ day: Day, today: Day) {
    if day == today {
      navigate(.main)
      return
    }
    let current = Grid(page, today, span, viewAnchor: viewAnchor)
    if page == .history(day) {
      let anchor = span == .month ? (viewAnchor ?? current.anchor) : current.anchor
      page = .browse(anchor)
      message = ""
    } else {
      viewAnchor = span == .month ? current.anchor : nil
      page = .history(day)
      message = ""
    }
  }
}
