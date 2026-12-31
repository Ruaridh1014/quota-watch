import Foundation
import WidgetKit

struct WidgetSnapshotData: Sendable {
  let now: Date
  let today: Day
  let codexUpcomingTitle: String?
  let codexUpcomingMonth: String?
  let codexUpcomingDay: String?
  let codexLastText: String
  let codexDays: Set<Day>
  let codexCardDays: Set<Day>

  let geminiUpcomingTitle: String?
  let geminiUpcomingMonth: String?
  let geminiUpcomingDay: String?
  let geminiLastText: String
  let geminiResetDays: Set<Day>
  let geminiLimitDays: Set<Day>

  let weekProvider: Provider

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

  func leafMonth(for provider: Provider) -> String? {
    provider == .codex ? codexUpcomingMonth : geminiUpcomingMonth
  }

  func leafDay(for provider: Provider) -> String? {
    provider == .codex ? codexUpcomingDay : geminiUpcomingDay
  }

  static func build(
    codexCache: Cache,
    geminiCache: GeminiCache,
    now: Date,
    weekProvider: Provider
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
    let cLast: String = {
      let past = cSnap.days.keys
        .filter { $0 <= today }
        .sorted(by: >)
        .compactMap { day -> String? in
          guard let auto = cSnap.days[day]?.auto else { return nil }
          if auto.status == .announced && auto.start == nil && auto.end == nil { return nil }
          if auto.stage(now) == .future { return nil }
          if let t = auto.end ?? auto.start, !auto.dateOnly {
            return "上次 \(day.month)/\(day.day) \(Beijing.time(t))"
          }
          return "上次 \(day.month)/\(day.day) 已重置"
        }
        .first
      return past ?? "等待公告更新"
    }()
    var cAutoDays = Set<Day>()
    var cCardDays = Set<Day>()
    for (day, entry) in cSnap.days {
      if entry.auto != nil { cAutoDays.insert(day) }
      if entry.card != nil { cCardDays.insert(day) }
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
    let gLast: String = {
      guard let latest = gSnap.latestReset else { return "等待公告更新" }
      let d = Day(latest.published)
      return "上次 \(d.month)/\(d.day) \(Beijing.time(latest.published))"
    }()
    var gResetDays = Set<Day>()
    var gLimitDays = Set<Day>()
    for (day, entry) in gSnap.days {
      if entry.reset != nil { gResetDays.insert(day) }
      if entry.limit != nil { gLimitDays.insert(day) }
    }

    return WidgetSnapshotData(
      now: now,
      today: today,
      codexUpcomingTitle: cUpcoming,
      codexUpcomingMonth: cMonth,
      codexUpcomingDay: cDay,
      codexLastText: cLast,
      codexDays: cAutoDays,
      codexCardDays: cCardDays,
      geminiUpcomingTitle: gUpcoming,
      geminiUpcomingMonth: gMonth,
      geminiUpcomingDay: gDay,
      geminiLastText: gLast,
      geminiResetDays: gResetDays,
      geminiLimitDays: gLimitDays,
      weekProvider: weekProvider)
  }

  static func placeholder(now: Date = Date(), weekProvider: Provider = .codex) -> WidgetSnapshotData {
    let today = Day(now)
    return WidgetSnapshotData(
      now: now,
      today: today,
      codexUpcomingTitle: nil,
      codexUpcomingMonth: nil,
      codexUpcomingDay: nil,
      codexLastText: "上次 \(today.adding(-1).month)/\(today.adding(-1).day) 10:00",
      codexDays: [today.adding(-3), today.adding(-2), today.adding(-1)],
      codexCardDays: [],
      geminiUpcomingTitle: nil,
      geminiUpcomingMonth: nil,
      geminiUpcomingDay: nil,
      geminiLastText: "上次 \(today.adding(-2).month)/\(today.adding(-2).day) 05:11",
      geminiResetDays: [today.adding(-2)],
      geminiLimitDays: [],
      weekProvider: weekProvider)
  }
}

enum WidgetStore {
  private static let weekProviderKey = "quotaWatch.weekWidget.provider"

  static var storage: Storage {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("QuotaWatchWidget", isDirectory: true)
    return Storage(base)
  }

  static func currentWeekProvider() -> Provider {
    let raw = UserDefaults.standard.string(forKey: weekProviderKey) ?? "codex"
    return Provider(rawValue: raw) ?? .codex
  }

  static func toggleWeekProvider() -> Provider {
    let next = currentWeekProvider().other
    UserDefaults.standard.set(next.rawValue, forKey: weekProviderKey)
    return next
  }

  static func loadCached(now: Date = Date()) -> WidgetSnapshotData {
    let store = storage
    return WidgetSnapshotData.build(
      codexCache: store.load(),
      geminiCache: store.loadGemini(),
      now: now,
      weekProvider: currentWeekProvider())
  }

  static func fetchLatest(now: Date = Date()) async -> WidgetSnapshotData {
    let store = storage
    var cCache = store.load()
    var gCache = store.loadGemini()

    let fetchCodex = Beijing.due(now, last: cCache.attempt) || cCache.feed == nil
    let fetchGemini = Beijing.due(now, last: gCache.attempt) || gCache.feed == nil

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
      weekProvider: currentWeekProvider())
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
