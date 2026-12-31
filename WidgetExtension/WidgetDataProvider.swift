import Foundation
import WidgetKit

struct WidgetDayDetail: Sendable, Hashable {
  let primary: String
  let secondary: String
  let compact: String
}

struct WidgetSnapshotData: Sendable {
  let now: Date
  let today: Day
  let codexUpcomingTitle: String?
  let codexUpcomingMonth: String?
  let codexUpcomingDay: String?
  let codexLastText: String
  let codexRecent: [String]
  let codexDays: Set<Day>
  let codexCardDays: Set<Day>
  let codexDayDetails: [Day: WidgetDayDetail]

  let geminiUpcomingTitle: String?
  let geminiUpcomingMonth: String?
  let geminiUpcomingDay: String?
  let geminiLastText: String
  let geminiRecent: [String]
  let geminiResetDays: Set<Day>
  let geminiLimitDays: Set<Day>
  let geminiDayDetails: [Day: WidgetDayDetail]
  let geminiDayDetailsWithLimits: [Day: WidgetDayDetail]

  let weekProvider: Provider
  let largeProvider: Provider
  let largeMonthOffset: Int
  let selectedSmallDay: Day?
  let selectedWeekDay: Day?
  let selectedLargeDay: Day?
  let dualCodexDetail: Bool
  let dualGeminiDetail: Bool

  func upcomingTitle(for provider: Provider, compact: Bool) -> String {
    let raw = provider == .codex ? codexUpcomingTitle : geminiUpcomingTitle
    if let raw { return raw }
    return compact ? "暂无预告" : noReset
  }

  func hasUpcoming(for provider: Provider) -> Bool {
    provider == .codex ? codexUpcomingTitle != nil : geminiUpcomingTitle != nil
  }

  func lastText(for provider: Provider) -> String {
    provider == .codex ? codexLastText : geminiLastText
  }

  func recentLines(for provider: Provider) -> [String] {
    provider == .codex ? codexRecent : geminiRecent
  }

  func leafMonth(for provider: Provider) -> String? {
    provider == .codex ? codexUpcomingMonth : geminiUpcomingMonth
  }

  func leafDay(for provider: Provider) -> String? {
    provider == .codex ? codexUpcomingDay : geminiUpcomingDay
  }

  func dayDetail(for day: Day, provider: Provider, showGeminiLimits: Bool) -> WidgetDayDetail {
    if provider == .codex {
      return codexDayDetails[day] ?? WidgetDayDetail(primary: "—", secondary: "—", compact: "暂无记录")
    }
    let map = showGeminiLimits ? geminiDayDetailsWithLimits : geminiDayDetails
    return map[day] ?? WidgetDayDetail(primary: "—", secondary: "—", compact: "暂无记录")
  }

  static func build(
    codexCache: Cache,
    geminiCache: GeminiCache,
    now: Date,
    state: WidgetUIState
  ) -> WidgetSnapshotData {
    let today = Day(now)
    let cSnap = Snapshot(codexCache, now)
    let gSnap = GeminiSnapshot(geminiCache, now)

    let cUpcoming: String? = cSnap.reset?.timing(now)
    let cMonth: String? = cSnap.reset.map { n in
      let d = Day(n.eventTime)
      let a = n.dateOnly ? n.start.map(Day.init) ?? d : d
      return a.month == d.month ? "\(d.month)月" : "\(a.month)–\(d.month)月"
    }
    let cDay: String? = cSnap.reset.map { n in
      let d = Day(n.eventTime)
      let a = n.dateOnly ? n.start.map(Day.init) ?? d : d
      return a == d ? String(format: "%02d", d.day) : "\(a.day)–\(d.day)"
    }
    var cAutoDays = Set<Day>()
    var cCardDays = Set<Day>()
    var cDetails = [Day: WidgetDayDetail]()
    var cRecent = [String]()
    var cLastShort: String?

    for day in cSnap.days.keys.sorted(by: >) {
      let entry = cSnap.days[day]!
      if entry.auto != nil { cAutoDays.insert(day) }
      if entry.card != nil { cCardDays.insert(day) }
      let pVal = entry.auto?.history(now).replacingOccurrences(of: "   ", with: " ") ?? "—"
      let sVal = entry.card?.history(now).replacingOccurrences(of: "   ", with: " ") ?? "—"
      let compact = entry.auto != nil ? pVal : (entry.card != nil ? sVal : "暂无记录")
      cDetails[day] = WidgetDayDetail(primary: pVal, secondary: sVal, compact: compact)
      if day <= today, let auto = entry.auto, auto.stage(now) != .future {
        if !(auto.status == .announced && auto.start == nil && auto.end == nil) {
          if cLastShort == nil {
            if let t = auto.end ?? auto.start, !auto.dateOnly {
              cLastShort = "上次 \(day.month)/\(day.day) \(Beijing.time(t))"
            } else {
              cLastShort = "上次 \(day.month)/\(day.day) 重置"
            }
          }
          if cRecent.count < 2 {
            cRecent.append("\(day.month)/\(day.day) · \(pVal)")
          }
        }
      }
    }

    let gNext = gSnap.upcomingReset
    let gUpcoming: String? = gNext.map { next in
      let d = Day(next.published)
      let t = Beijing.time(next.published)
      if d == today { return "今天 \(t)" }
      if d == today.adding(1) { return "明天 \(t)" }
      return "\(d.month)月\(d.day)日 \(t)"
    }
    let gMonth = gNext.map { "\(Day($0.published).month)月" }
    let gDay = gNext.map { String(format: "%02d", Day($0.published).day) }
    var gResetDays = Set<Day>()
    var gLimitDays = Set<Day>()
    var gDetails = [Day: WidgetDayDetail]()
    var gDetailsLimits = [Day: WidgetDayDetail]()
    var gRecent = [String]()
    var gLastShort: String?

    for day in gSnap.days.keys.sorted(by: >) {
      let entry = gSnap.days[day]!
      if entry.reset != nil { gResetDays.insert(day) }
      if entry.limit != nil { gLimitDays.insert(day) }
      let rVal = entry.reset?.historyValue(now: now).replacingOccurrences(of: "   ", with: " ") ?? "—"
      let lVal = entry.limit?.historyValue(now: now).replacingOccurrences(of: "   ", with: " ") ?? "—"
      gDetails[day] = WidgetDayDetail(primary: rVal, secondary: "—", compact: entry.reset != nil ? rVal : "暂无记录")
      gDetailsLimits[day] = WidgetDayDetail(
        primary: rVal,
        secondary: lVal,
        compact: entry.reset != nil ? rVal : (entry.limit != nil ? lVal : "暂无记录"))
      if let r = entry.reset, r.published <= now {
        if gLastShort == nil {
          gLastShort = "上次 \(day.month)/\(day.day) \(Beijing.time(r.published))"
        }
        if gRecent.count < 2 {
          gRecent.append("\(day.month)/\(day.day) · \(rVal)")
        }
      }
    }

    return WidgetSnapshotData(
      now: now,
      today: today,
      codexUpcomingTitle: cUpcoming,
      codexUpcomingMonth: cMonth,
      codexUpcomingDay: cDay,
      codexLastText: cLastShort ?? "等待公告更新",
      codexRecent: cRecent.isEmpty ? ["暂无近期记录"] : cRecent,
      codexDays: cAutoDays,
      codexCardDays: cCardDays,
      codexDayDetails: cDetails,
      geminiUpcomingTitle: gUpcoming,
      geminiUpcomingMonth: gMonth,
      geminiUpcomingDay: gDay,
      geminiLastText: gLastShort ?? "等待公告更新",
      geminiRecent: gRecent.isEmpty ? ["暂无近期记录"] : gRecent,
      geminiResetDays: gResetDays,
      geminiLimitDays: gLimitDays,
      geminiDayDetails: gDetails,
      geminiDayDetailsWithLimits: gDetailsLimits,
      weekProvider: state.weekProvider,
      largeProvider: state.largeProvider,
      largeMonthOffset: state.largeMonthOffset,
      selectedSmallDay: state.selectedSmallDay,
      selectedWeekDay: state.selectedWeekDay,
      selectedLargeDay: state.selectedLargeDay,
      dualCodexDetail: state.dualCodexDetail,
      dualGeminiDetail: state.dualGeminiDetail)
  }

  static func placeholder(now: Date = Date(), weekProvider: Provider = .codex) -> WidgetSnapshotData {
    let today = Day(now)
    let y = today.adding(-1)
    let g = today.adding(-2)
    let cDet = WidgetDayDetail(primary: "10:00 已重置", secondary: "—", compact: "10:00 已重置")
    let gDet = WidgetDayDetail(primary: "05:11 已重置", secondary: "—", compact: "05:11 已重置")
    return WidgetSnapshotData(
      now: now,
      today: today,
      codexUpcomingTitle: nil,
      codexUpcomingMonth: nil,
      codexUpcomingDay: nil,
      codexLastText: "上次 \(y.month)/\(y.day) 10:00",
      codexRecent: ["\(y.month)/\(y.day) · 10:00 已重置", "\(today.adding(-2).month)/\(today.adding(-2).day) · 08:00 已重置"],
      codexDays: [today.adding(-3), today.adding(-2), y],
      codexCardDays: [],
      codexDayDetails: [y: cDet],
      geminiUpcomingTitle: nil,
      geminiUpcomingMonth: nil,
      geminiUpcomingDay: nil,
      geminiLastText: "上次 \(g.month)/\(g.day) 05:11",
      geminiRecent: ["\(g.month)/\(g.day) · 05:11 已重置", "\(today.adding(-6).month)/\(today.adding(-6).day) · 06:51 已重置"],
      geminiResetDays: [g],
      geminiLimitDays: [],
      geminiDayDetails: [g: gDet],
      geminiDayDetailsWithLimits: [g: gDet],
      weekProvider: weekProvider,
      largeProvider: .codex,
      largeMonthOffset: 0,
      selectedSmallDay: nil,
      selectedWeekDay: nil,
      selectedLargeDay: nil,
      dualCodexDetail: false,
      dualGeminiDetail: false)
  }
}

struct WidgetUIState: Sendable {
  var weekProvider: Provider
  var largeProvider: Provider
  var largeMonthOffset: Int
  var selectedSmallDay: Day?
  var selectedWeekDay: Day?
  var selectedLargeDay: Day?
  var dualCodexDetail: Bool
  var dualGeminiDetail: Bool
}

enum WidgetStore {
  private static let weekProviderKey = "quotaWatch.weekWidget.provider"
  private static let largeProviderKey = "quotaWatch.largeWidget.provider"
  private static let largeMonthOffsetKey = "quotaWatch.largeWidget.monthOffset"
  private static let smallDayKey = "quotaWatch.smallWidget.dayKey"
  private static let weekDayKey = "quotaWatch.weekWidget.dayKey"
  private static let largeDayKey = "quotaWatch.largeWidget.dayKey"
  private static let dualCodexKey = "quotaWatch.dualWidget.codexDetail"
  private static let dualGeminiKey = "quotaWatch.dualWidget.geminiDetail"

  static var storage: Storage {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("QuotaWatchWidget", isDirectory: true)
    return Storage(base)
  }

  static func readUIState(now: Date = Date()) -> WidgetUIState {
    let defaults = UserDefaults.standard
    let today = Day(now)
    let wProv = Provider(rawValue: defaults.string(forKey: weekProviderKey) ?? "codex") ?? .codex
    let lProv = Provider(rawValue: defaults.string(forKey: largeProviderKey) ?? "codex") ?? .codex
    let monthOffset = max(-24, min(12, defaults.integer(forKey: largeMonthOffsetKey)))
    let smallDay = (defaults.object(forKey: smallDayKey) as? Int).flatMap { abs($0 - today.key) <= 7 ? Day(key: $0) : nil }
    let weekDay = (defaults.object(forKey: weekDayKey) as? Int).flatMap { abs($0 - today.key) <= 7 ? Day(key: $0) : nil }
    let largeDay = (defaults.object(forKey: largeDayKey) as? Int).map { Day(key: $0) }
    return WidgetUIState(
      weekProvider: wProv,
      largeProvider: lProv,
      largeMonthOffset: monthOffset,
      selectedSmallDay: smallDay,
      selectedWeekDay: weekDay,
      selectedLargeDay: largeDay,
      dualCodexDetail: defaults.bool(forKey: dualCodexKey),
      dualGeminiDetail: defaults.bool(forKey: dualGeminiKey))
  }

  @discardableResult
  static func toggleWeekProvider() -> Provider {
    let next = readUIState().weekProvider.other
    UserDefaults.standard.set(next.rawValue, forKey: weekProviderKey)
    return next
  }

  @discardableResult
  static func toggleLargeProvider() -> Provider {
    let next = readUIState().largeProvider.other
    UserDefaults.standard.set(next.rawValue, forKey: largeProviderKey)
    return next
  }

  static func shiftLargeMonth(by delta: Int) {
    let defaults = UserDefaults.standard
    let next = max(-24, min(12, defaults.integer(forKey: largeMonthOffsetKey) + delta))
    defaults.set(next, forKey: largeMonthOffsetKey)
    defaults.removeObject(forKey: largeDayKey)
  }

  static func jumpLargeToday() {
    let defaults = UserDefaults.standard
    defaults.set(0, forKey: largeMonthOffsetKey)
    defaults.removeObject(forKey: largeDayKey)
  }

  static func selectDay(_ dayKey: Int, target: String, todayKey: Int) {
    let defaults = UserDefaults.standard
    let key: String = {
      switch target {
      case "small": return smallDayKey
      case "large": return largeDayKey
      default: return weekDayKey
      }
    }()
    if dayKey == todayKey || defaults.object(forKey: key) as? Int == dayKey {
      defaults.removeObject(forKey: key)
      if target == "large" && dayKey == todayKey {
        defaults.set(0, forKey: largeMonthOffsetKey)
      }
    } else {
      defaults.set(dayKey, forKey: key)
    }
  }

  static func toggleDualDetail(side: String) {
    let defaults = UserDefaults.standard
    let key = side == "gemini" ? dualGeminiKey : dualCodexKey
    defaults.set(!defaults.bool(forKey: key), forKey: key)
  }

  static func loadCached(now: Date = Date()) -> WidgetSnapshotData {
    let store = storage
    return WidgetSnapshotData.build(
      codexCache: store.load(),
      geminiCache: store.loadGemini(),
      now: now,
      state: readUIState(now: now))
  }

  static func fetchLatest(force: Bool = false, now: Date = Date()) async -> WidgetSnapshotData {
    let store = storage
    var cCache = store.load()
    var gCache = store.loadGemini()

    let fetchCodex =
      cCache.feed == nil
      || (force ? cCache.cooldown(now) == 0 : Beijing.due(now, last: cCache.attempt))
    let fetchGemini =
      gCache.feed == nil
      || (force ? gCache.cooldown(now) == 0 : Beijing.due(now, last: gCache.attempt))

    if fetchCodex {
      let tag = cCache.feed == nil ? nil : cCache.tag
      let reply = await fetchCodexReply(tag: tag)
      cCache.apply(reply, now)
      store.save(cCache, "state.json")
    }
    if fetchGemini {
      let tag = gCache.feed == nil ? nil : gCache.tag
      let reply = await fetchGeminiReply(tag: tag)
      gCache.apply(reply, now)
      store.save(gCache, "gemini.json")
    }

    return WidgetSnapshotData.build(
      codexCache: cCache,
      geminiCache: gCache,
      now: now,
      state: readUIState(now: now))
  }

  private static func fetchCodexReply(tag: String?) async -> Reply {
    await withCheckedContinuation { continuation in
      let req = PublicRequest { reply in continuation.resume(returning: reply) }
      req.start(tag)
    }
  }

  private static func fetchGeminiReply(tag: String?) async -> GeminiReply {
    await withCheckedContinuation { continuation in
      let req = PublicRequest(gemini: { reply in continuation.resume(returning: reply) })
      req.start(tag)
    }
  }
}
