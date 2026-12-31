import Foundation

enum Kind: Int, Codable { case auto, card }
enum Phase: Int, Codable { case announced, confirmed, unconfirmed }
enum Stage: Int32 { case future, elapsed, done }
let noReset = "暂无下次重置预告"

// Codable keeps the 2.6/2.7 cache schema. Only plain values cross the Rust boundary.
struct Notice: Codable, Equatable {
  var kind: Kind
  var status: Phase
  var published: Date
  var start, end: Date?
  var deadline: Bool
  var dayOnly: Bool?
  var approximate: Bool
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
  func history(_ now: Date) -> String { label(now, true) }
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
    var rows = events.map(\.bridge)
    if rows.withUnsafeMutableBufferPointer({ rc_sort($0.baseAddress, $0.count) }) == 1 {
      events = rows.map(Notice.init(fromRust:))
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
    rows.reserveCapacity(min(1000, history.count))
    for row in history.prefix(1000) {
      var n = RCNotice()
      switch rc_normalize(raw(row), direct, bank, &n) {
      case 0: continue
      case 1: rows.append(n)
      default: return nil
      }
    }
    guard rows.withUnsafeMutableBufferPointer({ rc_sort($0.baseAddress, $0.count) }) == 1 else {
      return nil
    }
    let freshness = summary["freshness"] as? Object ?? [:]
    let check = stamp(freshness, "lastCheckedAt")
    guard check != Int64.min + 1 else { return nil }
    return Feed(
      events: rows.map(Notice.init(fromRust:)),
      delayed: freshness["reviewDelayed"] as? Bool == true || tag(freshness, "state") == 9,
      sourceCheck: check == .min ? nil : Date(ticks: check))
  }
}

enum Reply {
  case page(Feed, String?)
  case same
  case failed(String)
}
struct Cache: Codable {
  var feed: Feed?
  var attempt, success: Date?
  var tag, error: String?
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
    guard let latest = eventsList.first else { return nil }
    return "\(latest.published.ticks)|\(latest.kind.rawValue)|\(latest.eventTime.ticks)|\(latest.status.rawValue)"
  }
  private let eventsList: [Notice]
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
    reset = state.reset < 0 ? nil : events[Int(state.reset)]
    card = state.card < 0 ? nil : events[Int(state.card)]
    wake = Date(ticks: state.wake)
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
  var summaryTitle: String {
    kind == .reset ? "福利重置" : "额度调整"
  }
  var timeLabel: String {
    let day = Day(published)
    return "\(day.month)月\(day.day)日 \(Beijing.time(published))"
  }
  var historyValue: String {
    historyValue(now: .distantFuture)
  }
  func historyValue(now: Date) -> String {
    if published > now {
      return "\(Beijing.time(published))   " + (kind == .reset ? "待重置" : "待调整")
    }
    return "\(Beijing.time(published))   " + (kind == .reset ? "已重置" : "已调整")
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
      guard let ts = published,
        (-62_135_625_600...253_402_300_800).contains(ts.timeIntervalSince1970)
      else { continue }
      let rawKind = (row["kind"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "reset"
      let kind: GeminiKind = rawKind == "limit" ? .limit : .reset
      let title = (row["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let scope = (row["scope"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let author = (row["author"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      list.append(GeminiNotice(published: ts, kind: kind, title: title, scope: scope, author: author))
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

struct GeminiCache: Codable {
  var feed: GeminiFeed?
  var attempt, success: Date?
  var tag, error: String?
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
  struct Entries { var reset, limit: GeminiNotice? }
  let now: Date
  let today: Day
  private(set) var days = [Day: Entries]()
  let latestReset: GeminiNotice?
  let latestLimit: GeminiNotice?
  let upcomingReset: GeminiNotice?
  let wake: Date
  let failed: Bool
  private let latestEventReset: GeminiNotice?
  private let latestEventLimit: GeminiNotice?
  func latestID(includeLimits: Bool) -> String? {
    if includeLimits, let a = latestEventReset, let b = latestEventLimit {
      return a.published >= b.published ? a.id : b.id
    }
    return latestEventReset?.id ?? (includeLimits ? latestEventLimit?.id : nil)
  }
  init(_ cache: GeminiCache, _ now: Date) {
    self.now = now
    today = Day(now)
    failed = cache.error != nil
    let events = cache.feed?.events ?? []
    latestEventReset = events.first { $0.kind == .reset }
    latestEventLimit = events.first { $0.kind == .limit }
    latestReset = events.first { $0.kind == .reset && $0.published <= now }
    latestLimit = events.first { $0.kind == .limit && $0.published <= now }
    upcomingReset = events.filter { $0.kind == .reset && $0.published > now }.min { $0.published < $1.published }
    var nextWake = Beijing.next(now)
    if let target = upcomingReset?.published, target > now {
      nextWake = min(nextWake, target)
    }
    wake = nextWake
    for item in events {
      let day = Day(item.published)
      if item.kind == .reset {
        if days[day]?.reset == nil { days[day, default: Entries()].reset = item }
      } else if days[day]?.limit == nil {
        days[day, default: Entries()].limit = item
      }
    }
  }
}
