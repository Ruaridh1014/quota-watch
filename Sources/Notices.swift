import Foundation

enum Kind: Int, Codable { case auto, card }
enum Phase: Int, Codable { case announced, confirmed, unconfirmed }
enum Stage: Int32 { case future, elapsed, done }
let noReset = "暂无下次重置预告"

enum PlanCondition {
  /// Extracts a concise plan/tier restriction label like "(Plus以上)" or "(Pro以上)"
  /// from structured upstream audience/scope fields. Returns nil when unrestricted or unspecified.
  private static func isASCIIWord(_ byte: UInt8) -> Bool {
    (byte >= 97 && byte <= 122) || (byte >= 48 && byte <= 57) || byte == 95
  }
  private static func containsWord(_ lower: String, _ word: String) -> Bool {
    let haystack = Array(lower.utf8)
    let needle = Array(word.utf8)
    guard !needle.isEmpty, haystack.count >= needle.count else { return false }
    let lastStart = haystack.count - needle.count
    var i = 0
    while i <= lastStart {
      if haystack[i] == needle[0] {
        var matched = true
        for j in 1..<needle.count where haystack[i + j] != needle[j] {
          matched = false
          break
        }
        if matched {
          let beforeOK = i == 0 || !isASCIIWord(haystack[i - 1])
          let end = i + needle.count
          let afterOK = end == haystack.count || !isASCIIWord(haystack[end])
          if beforeOK && afterOK { return true }
        }
      }
      i += 1
    }
    return false
  }
  private static func containsPro500(_ lower: String) -> Bool {
    let bytes = Array(lower.utf8)
    let pro = Array("pro".utf8)
    let n500 = Array("500".utf8)
    guard bytes.count >= 6 else { return false }
    var i = 0
    while i <= bytes.count - 6 {
      if bytes[i] == pro[0], bytes[i + 1] == pro[1], bytes[i + 2] == pro[2],
        i == 0 || !isASCIIWord(bytes[i - 1])
      {
        var j = i + 3
        while j < bytes.count && (bytes[j] == 32 || bytes[j] == 9) { j += 1 }
        if j + 3 <= bytes.count, bytes[j] == n500[0], bytes[j + 1] == n500[1],
          bytes[j + 2] == n500[2], j + 3 == bytes.count || !isASCIIWord(bytes[j + 3])
        {
          return true
        }
      }
      i += 1
    }
    return false
  }

  static func label(from raw: String?) -> String? {
    guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
      return nil
    }
    let lower = text.lowercased()
    if lower.contains("not specified") || text.contains("未注明") {
      return nil
    }
    // Antigravity scopes such as "All Antigravity quotas; Carbon for paid Pro, Hydrogen for all" cover everyone.
    if lower.contains("all antigravity") && lower.contains("for all") {
      return nil
    }
    let hasPaid = lower.contains("paid") || text.contains("付费")
    let hasGo = containsWord(lower, "go")
    let hasPlus = containsWord(lower, "plus")
    let hasPro500 = containsPro500(lower)
    let hasPro = containsWord(lower, "pro")
    let hasUltra = containsWord(lower, "ultra")
    let hasBusiness = containsWord(lower, "business")
    if (lower.contains("all antigravity") || lower.contains("for all")) && !hasPaid {
      return nil
    }
    if hasGo && hasPlus { return "(Go以上)" }
    if hasPlus && (hasPro || hasBusiness) { return "(Plus以上)" }
    if hasPlus { return "(仅Plus)" }
    if hasPro500 { return "(Pro 500)" }
    if hasPro { return "(Pro以上)" }
    if hasUltra { return "(仅Ultra)" }
    if hasBusiness { return "(Business)" }
    if hasPaid { return "(付费套餐)" }
    return nil
  }
}

enum ResetAction {
  /// Returns a concise manual-action label ending in "重置" when a non-card reset
  /// requires active user interaction (e.g. clicking a holiday hat icon), or nil otherwise.
  static func label(title: String = "", quote: String = "", published: Date? = nil, kind: Kind = .auto) -> String? {
    // Codex banked reset cards are excluded per user requirement.
    guard kind != .card else { return nil }
    // Known Antigravity 2026-12-24 holiday reset (Beijing 2026-12-25 06:51) required clicking the Santa hat icon.
    if let published, abs(published.timeIntervalSince1970 - 1_798_152_684) <= 120 {
      return "点帽子重置"
    }
    let blob = (title + " " + quote).lowercased()
    // Exclude author-side phrasing like "my reset button" / "reset button pressed".
    if blob.contains("santa hat") || blob.contains("holiday hat") || blob.contains("点帽子") || blob.contains("圣诞帽") {
      return "点帽子重置"
    }
    if blob.contains("click the button") || blob.contains("click button") || blob.contains("点击按钮") {
      return "点按钮重置"
    }
    if blob.contains("claim your reset") || blob.contains("redeem") || blob.contains("领取后重置") || blob.contains("手动领取") {
      return "领取后重置"
    }
    if blob.contains("手动重置") {
      return "手动重置"
    }
    return nil
  }
}

// Codable keeps the 2.6/2.7 cache schema. Only plain values cross the Rust boundary.
struct Notice: Codable, Equatable {
  var kind: Kind
  var status: Phase
  var published: Date
  var start, end: Date?
  var deadline: Bool
  var dayOnly: Bool?
  var approximate: Bool
  var scope: String? = nil
  var actionHint: String? = nil
  var conditionLabel: String? { PlanCondition.label(from: scope) }
  var bridge: RCNotice {
    RCNotice(
      published: published.ticks, start: start?.ticks ?? .min, end: end?.ticks ?? .min,
      kind: Int64(kind.rawValue), phase: Int64(status.rawValue), deadline: deadline ? 1 : 0,
      precision: dayOnly.map { $0 ? 1 : 0 } ?? -1, approx: approximate ? 1 : 0)
  }
  var dateOnly: Bool { rc_date_only(bridge) == 1 }
  var eventTime: Date { Date(ticks: rc_event(bridge)) }
  func stage(_ now: Date) -> Stage { Stage(rawValue: rc_stage(bridge, now.ticks))! }
  private func label(_ now: Date, _ archived: Bool) -> String {
    withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 192) { memory in
      let n = rc_format(bridge, now.ticks, archived ? 1 : 0, memory.baseAddress, memory.count)
      return n > 0 ? String(decoding: memory.prefix(n), as: UTF8.self) : "—"
    }
  }
  func timing(_ now: Date) -> String { label(now, false) }
  func history(_ now: Date) -> String {
    let base = label(now, true)
    if kind != .card, let action = actionHint, base.hasSuffix("已重置") {
      return String(base.dropLast(3)) + action
    }
    return base
  }
}
extension Notice {
  init(fromRust n: RCNotice) {
    self.init(
      kind: Kind(rawValue: Int(n.kind))!, status: Phase(rawValue: Int(n.phase))!,
      published: Date(ticks: n.published), start: n.start == .min ? nil : Date(ticks: n.start),
      end: n.end == .min ? nil : Date(ticks: n.end), deadline: n.deadline == 1,
      dayOnly: n.precision < 0 ? nil : n.precision == 1, approximate: n.approx == 1)
  }
}

struct Feed: Codable {
  var events: [Notice]
  var delayed: Bool
  var sourceCheck: Date?
  mutating func sort() {
    var meta = [String: (String?, String?)]()
    for e in events where e.scope != nil || e.actionHint != nil {
      let key = "\(e.published.ticks)|\(e.kind.rawValue)|\(e.status.rawValue)"
      let existing = meta[key]
      meta[key] = (existing?.0 ?? e.scope, existing?.1 ?? e.actionHint)
    }
    var rows = events.map(\.bridge)
    if rows.withUnsafeMutableBufferPointer({ rc_sort($0.baseAddress, $0.count) }) == 1 {
      events = rows.map { r in
        var item = Notice(fromRust: r)
        if let m = meta["\(r.published)|\(r.kind)|\(r.phase)"] {
          item.scope = m.0
          item.actionHint = m.1
        }
        return item
      }
    }
  }
  static func parse(_ data: Data) -> Feed? {
    // Foundation decodes JSON and ISO 8601. Rust locates the public payload,
    // interprets the fields, reconciles duplicate announcements and sorts them.
    typealias Object = [String: Any]
    let range = data.withUnsafeBytes {
      rc_payload($0.bindMemory(to: UInt8.self).baseAddress, $0.count)
    }
    let offset = data.startIndex + Int(range.offset)
    guard range.length > 0, offset >= data.startIndex, offset + Int(range.length) <= data.endIndex,
      let root = try? JSONSerialization.jsonObject(
        with: data[offset..<(offset + Int(range.length))]) as? Object,
      let summary = root["summary"] as? Object, let history = summary["history"] as? [Object]
    else { return nil }
    func text(_ row: Object, _ key: String) -> String {
      (row[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
    func tag(_ row: Object, _ key: String) -> Int64 {
      var name = text(row, key)
      return name.withUTF8 { rc_tag($0.baseAddress, $0.count) }
    }
    func stamp(_ row: Object, _ key: String) -> Int64 {
      guard let value = row[key], !(value is NSNull) else { return .min }
      let raw = text(row, key)
      if raw.utf8.count == 10, key.hasPrefix("expected"), let date = Day(raw) {
        return date.adding(key == "expectedEnd" ? 1 : 0).midnight.ticks
      }
      return Beijing.parse(raw)?.ticks ?? (Int64.min + 1)
    }
    func raw(_ row: Object) -> RCRaw {
      let first: Int64 = text(row, "expectedStart").utf8.count == 10 ? 1 : 0
      let last: Int64 = text(row, "expectedEnd").utf8.count == 10 ? 2 : 0
      return RCRaw(
        published: stamp(row, "publishedAt"), start: stamp(row, "expectedStart"),
        end: stamp(row, "expectedEnd"),
        typeTag: tag(row, "type"), status: tag(row, "status"), state: tag(row, "state"),
        precision: tag(row, "timeKind"),
        approx: row["timeApproximate"] as? Bool == true ? 1 : 0, bare: first + last)
    }
    let direct = raw(summary["directReset"] as? Object ?? [:])
    let bank = raw(summary["bankedReset"] as? Object ?? [:])
    var rows = [RCNotice]()
    var scopes = [String: String]()
    var hints = [String: String]()
    rows.reserveCapacity(min(1000, history.count))
    for row in history.prefix(1000) {
      var n = RCNotice()
      switch rc_normalize(raw(row), direct, bank, &n) {
      case 0: continue
      case 1:
        rows.append(n)
        let key = "\(n.published)|\(n.kind)|\(n.phase)"
        let aud = text(row, "audience")
        let fallbackAud = text(row, "audienceZh")
        let chosen = !aud.isEmpty ? aud : (!fallbackAud.isEmpty ? fallbackAud : text(row, "scope"))
        if !chosen.isEmpty {
          scopes[key] = chosen
        }
        if let hint = ResetAction.label(
          title: text(row, "summaryZh"), quote: text(row, "note"),
          published: nil, kind: Kind(rawValue: Int(n.kind)) ?? .auto)
        {
          hints[key] = hint
        }
      default: return nil
      }
    }
    guard rows.withUnsafeMutableBufferPointer({ rc_sort($0.baseAddress, $0.count) }) == 1 else {
      return nil
    }
    let freshness = summary["freshness"] as? Object ?? [:]
    let check = stamp(freshness, "lastCheckedAt")
    guard check != Int64.min + 1 else { return nil }
    let notices = rows.map { r -> Notice in
      var item = Notice(fromRust: r)
      let key = "\(r.published)|\(r.kind)|\(r.phase)"
      item.scope = scopes[key]
      item.actionHint = hints[key]
      return item
    }
    return Feed(
      events: notices,
      delayed: freshness["reviewDelayed"] as? Bool == true || tag(freshness, "state") == 9,
      sourceCheck: check == .min ? nil : Date(ticks: check))
  }
}

enum Reply {
  case page(Feed, String?)
  case same
  case failed(String)
}
enum CodexForecast {
  private static func roundedDeadline(_ date: Date) -> Date {
    let sec = Int(floor(date.timeIntervalSince1970))
    return sec % 60 == 59 ? Date(timeIntervalSince1970: Double(sec + 1)) : date
  }
  /// Parses `official_signal` (preferred) or `teased_window`, plus confirmed `last_reset_at`
  /// from `https://codex-reset.com/api/forecast`.
  /// Returns `ok == false` only when the payload itself is malformed.
  static func parse(_ data: Data) -> (ok: Bool, notice: Notice?, lastReset: Notice?) {
    typealias Object = [String: Any]
    guard let root = try? JSONSerialization.jsonObject(with: data) as? Object,
      root["probabilities"] is Object || root["mode"] is String
    else { return (false, nil, nil) }
    let lastResetDate: Date? = (root["last_reset_at"] as? String).flatMap(Beijing.parse).flatMap {
      Beijing.isValidDate($0) ? $0 : nil
    }
    let confirmedLastReset: Notice? = lastResetDate.map { at in
      Notice(
        kind: .auto, status: .confirmed, published: at, start: nil, end: at,
        deadline: false, dayOnly: false, approximate: false)
    }
    func extract(_ key: String, requireDeadline: Bool) -> Notice? {
      guard let sig = root[key] as? Object,
        let atStr = sig["at"] as? String, let published = Beijing.parse(atStr),
        Beijing.isValidDate(published),
        let window = sig["window"] as? Object,
        let endStr = window["end_at"] as? String, let rawEnd = Beijing.parse(endStr),
        Beijing.isValidDate(rawEnd)
      else { return nil }
      if requireDeadline, let kind = window["target_kind"] as? String, kind != "deadline" {
        return nil
      }
      if let lastResetDate, lastResetDate >= published { return nil }
      let end = roundedDeadline(rawEnd)
      guard end > published else { return nil }
      return Notice(
        kind: .auto, status: .announced, published: published, start: nil, end: end,
        deadline: true, dayOnly: false, approximate: false)
    }
    if let official = extract("official_signal", requireDeadline: true) {
      return (true, official, confirmedLastReset)
    }
    if let teased = extract("teased_window", requireDeadline: false) {
      return (true, teased, confirmedLastReset)
    }
    return (true, nil, confirmedLastReset)
  }
}

struct Cache: Codable {
  var feed: Feed?
  var attempt, success: Date?
  var tag, error: String?
  // Optional forecast window & confirmed last_reset_at from codex-reset.com/api/forecast
  // used when whenreset.cn omits a deadline or lags behind marking a reset confirmed.
  var forecast: Notice?
  var forecastLastReset: Notice?
  var forecastAttempt: Date?
  mutating func apply(_ result: Reply, _ now: Date) {
    attempt = now
    switch result {
    case .page(let fresh, let etag):
      feed = fresh
      tag = etag
      error = nil
    case .same: error = feed == nil ? "暂无可用缓存" : nil
    case .failed(let reason): error = reason
    }
    if error == nil { success = now }
  }
  func cooldown(_ at: Date) -> Int { Int(rc_cooldown(at.ticks, attempt?.ticks ?? .min)) }
}
struct Snapshot {
  struct Entries { var auto, card: Notice? }
  let now: Date
  let today: Day
  private(set) var days = [Day: Entries]()
  let reset, card: Notice?
  let delayed, failed: Bool
  let wake: Date
  var headline: String { reset?.timing(now) ?? noReset }
  var latestID: String? {
    var candidates = [Notice]()
    if let first = eventsList.first { candidates.append(first) }
    if let r = reset { candidates.append(r) }
    if let lr = confirmedBackup { candidates.append(lr) }
    guard let latest = candidates.max(by: { $0.published < $1.published }) else { return nil }
    return "\(latest.published.ticks)|\(latest.kind.rawValue)|\(latest.eventTime.ticks)|\(latest.status.rawValue)"
  }
  private let eventsList: [Notice]
  private let confirmedBackup: Notice?
  init(_ cache: Cache, _ now: Date) {
    self.now = now
    today = Day(now)
    let source = cache.feed?.sourceCheck?.ticks ?? .min
    let stale = cache.error != nil || cache.feed?.delayed == true
    let events = cache.feed?.events ?? []
    eventsList = events
    let rows = events.map(\.bridge)
    var keys = [Int64](repeating: 0, count: rows.count)
    let state = rows.withUnsafeBufferPointer { values in
      keys.withUnsafeMutableBufferPointer { days in
        rc_snapshot(
          values.baseAddress, values.count, now.ticks, source, stale ? 1 : 0, days.baseAddress)
      }
    }
    var resolvedReset: Notice? = state.reset < 0 ? nil : events[Int(state.reset)]
    card = state.card < 0 ? nil : events[Int(state.card)]
    var nextWake = Date(ticks: state.wake)
    failed = cache.error != nil
    delayed = state.delayed == 1
    for (index, n) in events.enumerated() {
      guard keys[index] != .min else { continue }
      let day = Day(key: Int(keys[index]))
      if n.kind == .auto {
        if days[day]?.auto == nil { days[day, default: Entries()].auto = n }
      } else if days[day]?.card == nil {
        days[day, default: Entries()].card = n
      }
    }
    // Backfill confirmed reset timestamp from codex-reset.com when whenreset.cn lags behind
    // upgrading a reset from "announced" (undated) to "confirmed".
    var addedBackup: Notice?
    if let lr = cache.forecastLastReset, lr.published <= now.addingTimeInterval(600) {
      let day = Day(lr.eventTime)
      let alreadyConfirmed = events.contains {
        $0.kind == .auto && $0.status == .confirmed
          && abs($0.eventTime.timeIntervalSince(lr.eventTime)) < 12 * 3600
      }
      if !alreadyConfirmed && days[day]?.auto == nil {
        var merged = lr
        if let match = events.first(where: {
          $0.kind == .auto && abs($0.published.timeIntervalSince(lr.published)) < 6 * 3600
        }) {
          merged.scope = merged.scope ?? match.scope
          merged.actionHint = merged.actionHint ?? match.actionHint
        }
        days[day, default: Entries()].auto = merged
        addedBackup = merged
      }
    }
    confirmedBackup = addedBackup
    // Supplement missing deadline with codex-reset.com forecast when no curated deadline exists
    // and no confirmed reset has landed at or after the forecast announcement.
    if resolvedReset == nil, let f = cache.forecast, let end = f.end, end > now {
      let superseded = events.contains {
        $0.kind == .auto && $0.status == .confirmed && $0.published >= f.published
      } || (addedBackup.map { $0.published >= f.published } ?? false)
      if !superseded {
        resolvedReset = f
        let day = Day(f.eventTime)
        if days[day]?.auto == nil { days[day, default: Entries()].auto = f }
        if f.eventTime > now { nextWake = min(nextWake, f.eventTime) }
      }
    }
    reset = resolvedReset
    wake = nextWake
  }
}

// MARK: - Gemini / Antigravity Public Feed (https://www.geminireset.net/ id="gr-data")

enum GeminiKind: String, Codable, Equatable {
  case reset
  case limit
}

struct GeminiNotice: Codable, Equatable {
  var published: Date
  var kind: GeminiKind
  var title: String
  var scope: String
  var author: String
  var id: String { "\(published.ticks)|\(kind.rawValue)" }
  var shortScope: String {
    let clean = scope.replacingOccurrences(of: " (Antigravity)", with: "")
      .replacingOccurrences(of: " quotas", with: "")
      .components(separatedBy: ";")
      .first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if clean.isEmpty || clean.lowercased() == "all" { return "全员" }
    if clean.count > 14 { return "Antigravity" }
    return clean
  }
  var conditionLabel: String? { PlanCondition.label(from: scope) }
  var timeLabel: String {
    let day = Day(published)
    return "\(day.month)月\(day.day)日 \(Beijing.time(published))"
  }
  var actionLabel: String? {
    ResetAction.label(title: title, quote: "", published: published, kind: .auto)
  }
  func historyValue(now: Date) -> String {
    if published > now {
      return "\(Beijing.time(published))   待重置"
    }
    return "\(Beijing.time(published))   " + (actionLabel ?? "已重置")
  }
}

struct GeminiFeed: Codable, Equatable {
  var events: [GeminiNotice]
  var updated: String?
  static func parse(_ data: Data) -> GeminiFeed? {
    typealias Object = [String: Any]
    let range = data.withUnsafeBytes {
      rc_gr_payload($0.bindMemory(to: UInt8.self).baseAddress, $0.count)
    }
    let offset = data.startIndex + Int(range.offset)
    guard range.length > 0, offset >= data.startIndex, offset + Int(range.length) <= data.endIndex,
      let root = try? JSONSerialization.jsonObject(
        with: data[offset..<(offset + Int(range.length))]) as? Object,
      let rawResets = root["resets"] as? [Object]
    else { return nil }
    var list = [GeminiNotice]()
    list.reserveCapacity(min(500, rawResets.count))
    for row in rawResets.prefix(500) {
      let iso = (row["iso"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let dateStr = (row["date"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let published: Date? = Beijing.parse(iso) ?? Day(dateStr)?.midnight
      guard let ts = published, Beijing.isValidDate(ts) else { continue }
      let rawKind = (row["kind"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "reset"
      // Only keep actual quota reset events; skip limit/efficiency adjustment announcements.
      guard rawKind != "limit" else { continue }
      let title = (row["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let scope = (row["scope"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let author = (row["author"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      list.append(GeminiNotice(published: ts, kind: .reset, title: title, scope: scope, author: author))
    }
    list.sort { $0.published > $1.published }
    guard !list.isEmpty else { return nil }
    return GeminiFeed(events: list, updated: root["updated"] as? String)
  }
}

enum GeminiReply {
  case page(GeminiFeed, String?)
  case same
  case failed(String)
}

enum AntigravityBackup {
  /// Parses the real-time latest reset from `https://geminireset.app/api/v1/latest`.
  static func parse(_ data: Data) -> (ok: Bool, notice: GeminiNotice?) {
    typealias Object = [String: Any]
    guard let root = try? JSONSerialization.jsonObject(with: data) as? Object,
      let latest = root["latest"] as? Object
    else { return (false, nil) }
    let kind = (latest["kind"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard kind == "quota_reset" else { return (true, nil) }
    let scope = (latest["scope"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let iso = (latest["announcedAt"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard let ts = Beijing.parse(iso), Beijing.isValidDate(ts) else { return (false, nil) }
    let titleObj = latest["title"] as? Object
    let title = ((titleObj?["zh"] as? String) ?? (titleObj?["en"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let author = (latest["author"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return (true, GeminiNotice(published: ts, kind: .reset, title: title, scope: scope, author: author))
  }
}

struct GeminiCache: Codable {
  var feed: GeminiFeed?
  var attempt, success: Date?
  var tag, error: String?
  // Optional latest reset backup from geminireset.app/api/v1/latest.
  var backupLatest: GeminiNotice?
  var backupAttempt: Date?
  mutating func apply(_ result: GeminiReply, _ now: Date) {
    attempt = now
    switch result {
    case .page(let fresh, let etag):
      feed = fresh
      tag = etag
      error = nil
    case .same: error = feed == nil ? "暂无可用缓存" : nil
    case .failed(let reason): error = reason
    }
    if error == nil { success = now }
  }
  func cooldown(_ at: Date) -> Int { Int(rc_cooldown(at.ticks, attempt?.ticks ?? .min)) }
}

struct GeminiSnapshot {
  struct Entries { var reset: GeminiNotice? }
  let now: Date
  let today: Day
  private(set) var days = [Day: Entries]()
  let latestReset: GeminiNotice?
  let upcomingReset: GeminiNotice?
  let wake: Date
  let failed: Bool
  let latestID: String?
  init(_ cache: GeminiCache, _ now: Date) {
    self.now = now
    today = Day(now)
    failed = cache.error != nil
    var resets = (cache.feed?.events ?? []).filter { $0.kind == .reset }
    // Merge backup latest reset if newer (with 60s dedup tolerance against the primary ledger).
    if let b = cache.backupLatest, b.kind == .reset {
      let duplicate = resets.contains { abs($0.published.timeIntervalSince(b.published)) <= 60 }
      if !duplicate {
        resets.append(b)
        resets.sort { $0.published > $1.published }
      }
    }
    latestID = resets.first?.id
    latestReset = resets.first { $0.published <= now }
    upcomingReset = resets.filter { $0.published > now }.min { $0.published < $1.published }
    var nextWake = Beijing.next(now)
    if let target = upcomingReset?.published, target > now {
      nextWake = min(nextWake, target)
    }
    wake = nextWake
    for item in resets {
      let day = Day(item.published)
      if days[day]?.reset == nil { days[day, default: Entries()].reset = item }
    }
  }
}
