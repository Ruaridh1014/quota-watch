import Foundation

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
  static let width = 273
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
  var title: String { self == .codex ? "Codex" : "Gemini" }
  var other: Provider { self == .codex ? .gemini : .codex }
}

enum Action: Hashable {
  case go(Page)
  case pickDay(Day)
  case provider(Provider)
  case toggle, records, refresh, lock, startup, restore, quit, contrast, dismiss
  case geminiLimits, desktopWindow, hideWindow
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
  static let menu: [(Action, String)] = [
    (.desktopWindow, "显示桌面悬浮窗"), (.contrast, "加深背景"), (.geminiLimits, "显示 Gemini 提额"),
    (.lock, "锁定位置"), (.startup, "登录时自动启动"), (.restore, "移回主屏右上角"),
    (.refresh, "立即刷新"), (.go(.exit), "退出日历"),
  ]
  var provider: Provider = .codex
  var page: Page = .main
  var span: Span = .week
  // Preserves the displayed month when inspecting an adjacent-month gray day in month view.
  var viewAnchor: Day? = nil
  var busy = false
  var locked = false
  var startup = false
  var deeper = false
  var showGeminiLimits = false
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
    // Leftmost 14..66pt is the 2-logo switcher; rightmost 172..273pt holds "记录", "…" and "隐藏".
    return showsSwitcher ? (68..<172).contains(x) : (48..<225).contains(x)
  }
  mutating func navigate(_ next: Page) {
    page = next
    viewAnchor = nil
    message = ""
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
