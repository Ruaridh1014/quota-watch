import AppKit
import Foundation

var checks = 0
@MainActor func expect(_ ok: Bool, _ label: String, line: Int = #line) {
  precondition(ok, "第 \(line) 行检查失败：\(label)")
  checks += 1
}
func day(_ s: String) -> Day { Day(s)! }
func stamp(_ s: String) -> Date { Beijing.parse(s)! }
let today = day("2026-12-30")
let monday = day("2026-12-28")
let sunday = day("2027-01-03")
let week = Grid(.main, today, .week)
let month = Grid(.main, today, .month)
let six = Grid(.browse(day("2026-03-01")), today, .month)
let leap = Grid(.browse(day("2024-02-01")), today, .month)
expect(week.start == day("2026-12-29") && week.day(1) == today && week.title == "12/29 – 1/4", "跨年周且今天固定左二")
expect(week.weekdayLabels == ["二", "三", "四", "五", "六", "日", "一"], "星期表头随今天轮转")
expect(week.shift(1) == .go(.browse(day("2027-01-06"))), "跨年翻周")
expect(week.shift(-1) == .go(.browse(day("2026-12-23"))), "上一周")
expect(Grid(.main, day("2026-03-01"), .week).title == "2/28 – 3/6", "跨月周")
expect(month.rows == 5 && month.title == "2026年12月", "五行月历")
expect(month.shift(1) == .go(.browse(day("2027-01-01"))), "跨年翻月")
expect(month.shift(-1) == .go(.browse(day("2026-11-01"))), "上一月")
expect(month.day(0) == day("2026-12-01"), "月初起始日期")
expect(month.day(34) == day("2027-01-04"), "月末相邻日期")
expect(six.rows == 6 && six.day(35) == day("2026-03-31"), "第六行")
expect(leap.day(30) == day("2024-02-29"), "闰年")
expect(Day("2025-02-29") == nil, "非法日期")
expect(Grid(.main, day("2021-02-01"), .month).rows == 5, "最少五行")
for grid in [week, month, six, leap] {
  for row in 0..<grid.rows {
    for col in 0..<7 {
      let index = row * 7 + col
      expect(grid.day(index) == grid.start.adding(index), "日期顺序")
      expect((24...32).contains(grid.top(row + 1) - grid.top(row)), "日期按钮高度")
    }
  }
  expect(grid.day(-1) == nil && grid.day(grid.rows * 7) == nil, "边界")
}
var ui = ScreenState()
expect(ui.span.height == 210 && ui.page == .main && !ui.startup && !ui.deeper, "首次启动")
for span: Span in [.week, .month] {
  ui.span = span
  ui.page = .main
  ui.panelWidth = 344
  expect(
    !ui.canDrag(x: 30, fromTop: 18) && ui.canDrag(x: 140, fromTop: 18)
      && ui.canDrag(x: 196, fromTop: 21) && !ui.canDrag(x: 260, fromTop: 21)
      && !ui.canDrag(x: 315, fromTop: 21), "标题拖动不拦截双家切换和按钮")
  ui.navigate(.history(sunday))
  expect(
    !ui.canDrag(x: 27, fromTop: 18) && ui.canDrag(x: 140, fromTop: 18)
      && !ui.canDrag(x: 260, fromTop: 18) && ui.showsSwitcher, "日期记录页保留双家切换")
  expect(ui.page.back == .browse(sunday), "返回保留选中日期")
  let grid = Grid(ui.page, today, span)
  expect((0..<grid.rows * 7).compactMap(grid.day).contains(sunday), "切换保留选中日期")
  ui.navigate(.exit)
  expect(ui.page.back == .settings, "退出页返回设置")
  expect(ui.canDrag(x: 260, fromTop: 18) && !ui.canDrag(x: 315, fromTop: 18), "设置页右侧空白可拖动且不拦截关闭按钮")
  ui.locked = true
  expect(!ui.canDrag(x: 111, fromTop: 11), "锁定")
  ui.locked = false
}
do {
  var narrowUI = ScreenState()
  narrowUI.panelWidth = 307
  expect(narrowUI.canDrag(x: 80, fromTop: 18) && !narrowUI.canDrag(x: 25, fromTop: 18), "1024屏收起品牌文字后扩大可拖动区域")
}
do {
  var recUI = ScreenState()
  recUI.navigate(.main)
  expect(recUI.toggleRecords(today: today) && recUI.page == .history(today), "首页点记录打开今天记录")
  expect(recUI.toggleRecords(today: today) && recUI.page == .main, "今天记录页再点记录回到首页")
  recUI.navigate(.browse(today))
  expect(recUI.toggleRecords(today: today) && recUI.page == .history(today), "当前回到今天周视图点记录打开今天记录")
  recUI.navigate(.history(day("2026-12-28")))
  expect(!recUI.toggleRecords(today: today) && recUI.page == .history(day("2026-12-28")), "非今天记录页点记录无反应")
  recUI.span = .month
  recUI.navigate(.browse(day("2026-11-01")))
  expect(!recUI.toggleRecords(today: today) && recUI.page == .browse(day("2026-11-01")), "浏览其他月份点记录无反应")
  recUI.navigate(.history(day("2026-11-05")))
  expect(!recUI.toggleRecords(today: today) && recUI.page == .history(day("2026-11-05")), "其他月份记录页点记录无反应")
}
var navUI = ScreenState()
navUI.span = .month
navUI.navigate(.main)
navUI.selectDay(day("2027-01-01"), today: today)
let keptDec = Grid(navUI.page, today, navUI.span, viewAnchor: navUI.viewAnchor)
expect(keptDec.title == "2026年12月" && navUI.page == .history(day("2027-01-01")), "月历点灰色跨月日期不跳月")
expect(keptDec.shift(1) == .go(.browse(day("2027-01-01"))), "选中跨月日期后翻月不跳过一月")
navUI.selectDay(day("2027-01-01"), today: today)
expect(navUI.page == .browse(day("2026-12-01")) && navUI.viewAnchor == day("2026-12-01"), "取消选中停留在当前月")
navUI.selectDay(day("2027-01-04"), today: today)
let keptDecEdge = Grid(navUI.page, today, navUI.span, viewAnchor: navUI.viewAnchor)
expect(keptDecEdge.title == "2026年12月" && keptDecEdge.rows == 5, "点末尾跨月日期不跳到下月")
let collapseWeek = Grid(navUI.page, today, .week, viewAnchor: navUI.viewAnchor)
expect((0..<7).compactMap(collapseWeek.day).contains(day("2027-01-04")), "收起到周视图保留所选跨月日期")
navUI.navigate(.main)
expect(navUI.viewAnchor == nil, "回今天清空月历锚点")
navUI.selectDay(day("2026-12-29"), today: today)
expect(navUI.page == .history(day("2026-12-29")), "点击非今天日期查看记录")
navUI.selectDay(today, today: today)
expect(navUI.page == .main && navUI.viewAnchor == nil, "点击日历里的今天与今天按钮一致回到首页")
navUI.navigate(.browse(day("2027-01-01")))
navUI.selectDay(today, today: today)
expect(
  navUI.page == .main && navUI.viewAnchor == nil
    && Grid(navUI.page, today, navUI.span, viewAnchor: navUI.viewAnchor).title == "2026年12月",
  "在次月点击灰色今天也回到当月首页")
navUI.navigate(.history(today))
navUI.selectDay(today, today: today)
expect(navUI.page == .main, "从记录页点击今天回到首页")
let file = try Data(contentsOf: URL(fileURLWithPath: "Tests/example.html"))
let sample = Feed.parse(file)!
let page = String(decoding: file, as: UTF8.self)
let night = stamp("2026-12-27T21:00:00+08:00")
let cutoff = stamp("2026-12-28T08:00:00+08:00")
var cache = Cache(feed: sample)
expect(sample.events.count == 3 && sample.delayed, "解析公开数据")
expect(sample.events[0].status == .announced && sample.events[1].status == .confirmed, "同帖多轮")
expect(sample.events[2].kind == .card && sample.events[0].end == cutoff, "卡片和时区")
expect(Snapshot(cache, night).headline == "明天 08:00 前", "明天")
expect(Snapshot(cache, cutoff - 1).headline == "今天 08:00 前", "截止前")
expect(
  Snapshot(cache, cutoff).headline == noReset && Snapshot(Cache(), night).headline == noReset, "无预告"
)
expect(Snapshot(cache, cutoff).days[monday]?.auto?.history(cutoff) == "08:00   已重置", "历史到期保留时间")
expect(Snapshot(cache, cutoff).days[today] == nil, "空日期")
expect(
  Snapshot(cache, cutoff - 1).wake == cutoff && Snapshot(cache, cutoff).wake == cutoff + 900, "定时器")
expect(Beijing.next(sunday.midnight - 1) == sunday.midnight, "午夜")
expect(
  Beijing.due(night, last: night - 86400) && Beijing.due(night, last: night + 301), "休眠或系统时钟变动后补查")
expect(!Beijing.due(night + 200, last: night), "同一刻钟不重试")
var last = night
var polls = 0
for minute in 1...1440 {
  let date = night + TimeInterval(60 * minute)
  if Beijing.due(date, last: last) {
    polls += 1
    last = date
  }
}
expect(polls == 96, "全天 96 次")
var broad = sample.events[0]
broad.start = stamp("2026-12-29T16:00:00+08:00")
broad.end = stamp("2026-12-30T16:00:00+08:00")
broad.published = stamp("2026-12-29T08:58:05+08:00")
broad.deadline = false
broad.dayOnly = true
let actual = stamp("2026-12-30T10:00:00+08:00")
expect(broad.timing(actual) == "12月29日–30日", "纯日期")
var legacy = broad
legacy.dayOnly = nil
expect(legacy.dateOnly && legacy.timing(actual) == "12月29日–30日", "缺精度的整天")
legacy.dayOnly = false
expect(legacy.timing(actual) == "昨天 16:00 至 今天 16:00", "有时刻的区间")
expect(legacy.history(broad.end!) == "16:00   已重置", "区间结束保留时间")
var update = sample.events[0]
update.end = actual
update.published = actual - 1200
update.status = .unconfirmed
let precise = Cache(feed: Feed(events: [update, broad], delayed: false))
expect(Snapshot(precise, actual - 1).headline == "今天 10:00 前", "精确更新")
expect(Snapshot(precise, actual).headline == noReset, "旧预告不得复现")
expect(Snapshot(precise, actual).days[today]?.auto?.history(actual) == "10:00   已重置", "同日多条保留时间")
update.approximate = true
update.deadline = false
update.start = update.end
update.end = nil
expect(update.timing(actual - 1) == "约 今天 10:00 起", "约和起")
update.start = nil
expect(update.history(actual) == "已重置", "无时刻历史归档")
var undatedAnnounced = update
undatedAnnounced.status = .announced
undatedAnnounced.published = day("2026-12-31").midnight + 3600
undatedAnnounced.start = nil
undatedAnnounced.end = nil
let undatedSnap = Snapshot(Cache(feed: Feed(events: [undatedAnnounced], delayed: false)), day("2026-12-31").midnight + 7200)
expect(undatedSnap.days[day("2026-12-31")] == nil && undatedSnap.headline == noReset, "未定时自动重置预告不画幽灵蓝点")
let forecastSample = Data(
  #"{"mode":"announced","last_reset_at":"2026-12-30T01:37:03.000Z","official_signal":{"at":"2026-12-31T04:13:28.000Z","window":{"end_at":"2027-01-01T07:59:59.999Z","target_kind":"deadline"}}}"#.utf8)
let parsedForecast = CodexForecast.parse(forecastSample)
expect(parsedForecast.ok && parsedForecast.notice != nil, "解析 codex-reset.com 预告窗口")
let mergedNow = Beijing.parse("2026-12-31T18:55:00+08:00")!
var mergedCache = Cache(feed: Feed(events: [undatedAnnounced], delayed: false), forecast: parsedForecast.notice)
let mergedSnap = Snapshot(mergedCache, mergedNow)
expect(mergedSnap.headline == "明天 16:00 前", "无定时时融合预告显示明天 16:00 前")
expect(mergedSnap.days[day("2027-01-01")]?.auto != nil, "融合预告在次日显示蓝点")
let staleForecastSample = Data(
  #"{"mode":"announced","last_reset_at":"2026-12-31T06:00:00.000Z","official_signal":{"at":"2026-12-31T04:13:28.000Z","window":{"end_at":"2027-01-01T07:59:59.999Z","target_kind":"deadline"}}}"#.utf8)
expect(CodexForecast.parse(staleForecastSample).ok && CodexForecast.parse(staleForecastSample).notice == nil, "已落地重置不复活旧预告")
let nySample = Data(
  #"{"mode":"model","last_reset_at":"2027-01-01T01:09:01.000Z","official_signal":null,"teased_window":null}"#.utf8)
let parsedNY = CodexForecast.parse(nySample)
expect(parsedNY.ok && parsedNY.lastReset != nil, "解析副源 last_reset_at 已确认重置")
let nyNow = Beijing.parse("2027-01-01T16:00:00+08:00")!
let nyAnnounced = Notice(
  kind: .auto, status: .announced, published: Beijing.parse("2027-01-01T09:10:43+08:00")!,
  start: nil, end: nil, deadline: false, dayOnly: nil, approximate: false, scope: "Plus users")
let dec31Tease = Notice(
  kind: .auto, status: .announced, published: Beijing.parse("2026-12-31T13:36:44+08:00")!,
  start: nil, end: nil, deadline: false, dayOnly: nil, approximate: false)
let nySnap = Snapshot(
  Cache(feed: Feed(events: [nyAnnounced, dec31Tease], delayed: false), forecastLastReset: parsedNY.lastReset),
  nyNow)
expect(nySnap.days[day("2026-12-31")] == nil, "纯预告不误报为昨日重置")
expect(nySnap.days[day("2027-01-01")]?.auto?.history(nyNow) == "09:09   已重置", "副源补全当天已确认重置时间")
expect(nySnap.days[day("2027-01-01")]?.auto?.conditionLabel == "(仅Plus)", "副源补全合并同事件套餐限制")
var confirmedAfter = undatedAnnounced
confirmedAfter.status = .confirmed
confirmedAfter.published = Beijing.parse("2026-12-31T15:00:00+08:00")!
mergedCache.feed = Feed(events: [confirmedAfter], delayed: false)
expect(Snapshot(mergedCache, mergedNow).headline == noReset, "主源确认重置后抑制副源预告")
let fReq = PublicRequest.request(nil, endpoint: PublicRequest.forecastEndpoint)
expect(fReq.url?.absoluteString == "https://codex-reset.com/api/forecast" && !fReq.httpShouldHandleCookies, "副源预告匿名直连")
var card = sample.events[0]
card.kind = .card
card.end = night + 3600
let both = Cache(feed: Feed(events: [card] + sample.events, delayed: false))
expect(Snapshot(both, night).card?.timing(night) == "今天 22:00 前", "发卡预告")
expect(Snapshot(both, night + 3600).card?.history(night + 3600) == "22:00   已发卡", "已发卡")
expect(Snapshot(both, night + 3600).headline == "明天 08:00 前", "自动预告不受发卡影响")
expect(Snapshot(both, monday.midnight).card == nil, "次日移除已发卡")
card.end = nil
expect(card.history(night) == "发卡预告", "无时刻发卡")
expect(card.history(monday.midnight) == "已发卡", "过去日期无时刻发卡不写预告")
let plain = page.replacingOccurrences(
  of: #""timeKind":"deadline","expectedEnd":"2026-12-28T00:00:00Z""#,
  with: #""timeKind":"day","expectedStart":"2027-01-01""#)
let bare = Cache(feed: Feed.parse(Data(plain.utf8)))
let jan2 = day("2027-01-02").midnight
expect(Snapshot(bare, jan2 - 1).headline == "1月1日", "整天预告")
expect(Snapshot(bare, jan2).headline == noReset, "整天预告到期")
expect(Feed.parse(Data("<html/>".utf8)) == nil, "缺少数据")
expect(
  Feed.parse(Data(page.replacingOccurrences(of: "T00:00:00Z", with: "T00:00:00").utf8)) == nil,
  "缺少时区")
let removed = page.replacingOccurrences(of: #""state":"announced""#, with: #""state":"withdrawn""#)
expect(Feed.parse(Data(removed.utf8))?.events.count == 2, "已撤回")
let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let store = Storage(temp)
defer { try? FileManager.default.removeItem(at: temp) }
cache.apply(.page(sample, "\"tag\""), night)
expect(
  cache.cooldown(night) == 5 && cache.cooldown(night + 299) == 1
    && cache.cooldown(night + 300) == 0, "刷新冷却")
cache.apply(.failed("连接失败"), night + 600)
expect(cache.success == night && cache.attempt == night + 600 && cache.error != nil, "断网")
expect(store.save(cache, "state.json"), "缓存写入")
var reloaded = store.load()
expect(reloaded.feed?.events == sample.events && reloaded.success == night, "重启读取")
expect(Snapshot(reloaded, night + 600).headline == "明天 08:00 前", "离线显示")
reloaded.apply(.same, night + 1200)
expect(reloaded.error == nil && reloaded.success == night + 1200, "304")
let encoded = try JSONEncoder().encode(reloaded)
expect(!String(decoding: encoded, as: UTF8.self).contains("sourceUrl"), "最小缓存")
let position = Position(x: 1791, top: 1370, locked: true)
expect(store.save(position, "position.json"), "位置保存")
let saved: Position? = store.read("position.json")
expect(saved?.locked == true && saved?.x == 1791, "位置恢复")
expect(
  position.frame(in: CGRect(x: -1600, y: 0, width: 1600, height: 900), height: 210).origin
    == CGPoint(x: -344, y: 690), "拔出显示器")
let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
expect(
  Position().frame(in: screen, height: 210) == CGRect(x: 1552, y: 848, width: 344, height: 210),
  "恢复主屏")
try Data("{}".utf8).write(to: temp.appendingPathComponent("state.json"))
expect(store.load().attempt == nil, "无效缓存")
expect(
  PublicRequest.safe("W/\"abc\"") != nil && PublicRequest.safe("\"bad\"\r\nCookie: x") == nil, "请求头"
)
let config = PublicRequest.config()
expect(
  config.httpCookieStorage == nil && !config.httpShouldSetCookies
    && config.urlCredentialStorage == nil && config.urlCache == nil, "禁用会话")
let request = PublicRequest.request(nil)
expect(
  request.url?.absoluteString == "https://whenreset.cn/zh/" && !request.httpShouldHandleCookies
    && request.httpMethod == "GET", "唯一来源")
expect(
  request.value(forHTTPHeaderField: "Authorization") == nil
    && request.value(forHTTPHeaderField: "Cookie") == nil, "匿名")
let grSample = Data(
  #"<html><script type="application/json" id="gr-data">{"updated":"2026-12-31","resets":[{"date":"2026-12-28","iso":"2026-12-28T21:11:06Z","title":"Resetting Gemini","scope":"Neon; Gemini","author":"@_mohansolo","kind":"reset"},{"date":"2026-11-25","iso":"2026-11-25T17:24:07Z","title":"Cache raised","scope":"Neon","author":"@_mohansolo","kind":"limit"}]}</script></html>"#.utf8)
let grFeed = GeminiFeed.parse(grSample)!
expect(grFeed.events.count == 1 && grFeed.events[0].kind == .reset, "解析 Gemini 仅保留重置公告并过滤提额")
expect(grFeed.events[0].shortScope == "Neon" && Day(grFeed.events[0].published) == day("2026-12-29"), "Gemini 北京时间归档日")
expect(GeminiFeed.parse(Data("<html/>".utf8)) == nil, "Gemini 缺少数据")
var gCache = GeminiCache()
gCache.apply(.page(grFeed, "\"g1\""), night)
let gSnap = GeminiSnapshot(gCache, cutoff)
expect(gSnap.days[day("2026-11-26")] == nil, "Gemini 提额调整不进入日历")
expect(gSnap.latestReset == nil, "Gemini 历史重置不误选未来公告")
expect(gSnap.upcomingReset?.id == grFeed.events[0].id, "Gemini 未来预告")
expect(gSnap.wake == Beijing.next(cutoff), "Gemini 远期预告按 15 分钟唤醒")
let soonSnap = GeminiSnapshot(gCache, grFeed.events[0].published - 60)
expect(soonSnap.wake == grFeed.events[0].published, "Gemini 近期预告精准纳入唤醒时间")
expect(grFeed.events[0].historyValue(now: cutoff) == "05:11   待重置", "Gemini 未来事件不误标已重置")
expect(grFeed.events[0].historyValue(now: day("2026-12-30").midnight) == "05:11   已重置", "Gemini 历史事件标已重置")
expect(GeminiSnapshot(gCache, day("2026-12-30").midnight).latestReset?.timeLabel == "12月29日 05:11", "Gemini 快照")
expect(GeminiSnapshot(gCache, day("2026-12-30").midnight).upcomingReset == nil, "Gemini 历史公告不当作下次预告")
expect(gSnap.latestID == grFeed.events[0].id, "Gemini 消息指纹")
expect(store.save(gCache, "gemini.json") && store.loadGemini().feed?.events.count == 1, "Gemini 独立缓存")
var unsortedGemini = gCache
unsortedGemini.feed?.events.append(GeminiNotice(published: grFeed.events[0].published - 86400, kind: .reset, title: "older", scope: "all", author: ""))
unsortedGemini.feed?.events.reverse()
expect(store.save(unsortedGemini, "gemini_unsorted.json"), "保存未排序 Gemini 缓存")
let badStore = Storage(temp)
try Data(contentsOf: temp.appendingPathComponent("gemini_unsorted.json")).write(to: temp.appendingPathComponent("gemini.json"))
expect(badStore.loadGemini().feed?.events.first?.id == grFeed.events[0].id, "Gemini 重启读取重排序")
let gReq = PublicRequest.request(nil, endpoint: PublicRequest.geminiEndpoint)
expect(
  gReq.url?.absoluteString == "https://www.geminireset.net/" && !gReq.httpShouldHandleCookies
    && gReq.value(forHTTPHeaderField: "Cookie") == nil, "Antigravity 匿名直连")
expect(Provider.gemini.title == "Antigravity", "界面显示名改为 Antigravity")
let agBackupData = Data(
  #"{"version":1,"latest":{"id":"999","scope":"antigravity","kind":"quota_reset","title":{"zh":"新年重置"},"author":"@_mohansolo","announcedAt":"2026-12-31T08:00:00.000Z"}}"#.utf8)
let agBackupParsed = AntigravityBackup.parse(agBackupData)
expect(agBackupParsed.ok && agBackupParsed.notice != nil, "解析 geminireset.app 备用源")
var agMerged = gCache
agMerged.backupLatest = agBackupParsed.notice
let agMergedSnap = GeminiSnapshot(agMerged, day("2026-12-31").midnight + 17 * 3600)
expect(agMergedSnap.days[day("2026-12-31")]?.reset != nil && agMergedSnap.latestID == agBackupParsed.notice?.id, "备用源补入更新的 Antigravity 重置")
let agDupData = Data(
  #"{"version":1,"latest":{"id":"2137657618319728735","scope":"antigravity","kind":"quota_reset","announcedAt":"2026-12-28T21:11:10.000Z"}}"#.utf8)
var agDup = gCache
agDup.backupLatest = AntigravityBackup.parse(agDupData).notice
expect(GeminiSnapshot(agDup, cutoff).latestID == grFeed.events[0].id, "备用源 60 秒内重复公告自动去重")
let agReq = PublicRequest.request(nil, endpoint: PublicRequest.antigravityBackupEndpoint)
expect(agReq.url?.absoluteString == "https://geminireset.app/api/v1/latest" && !agReq.httpShouldHandleCookies, "Antigravity 备用源匿名直连")
expect(PlanCondition.label(from: "Not specified") == nil && PlanCondition.label(from: "原帖未注明") == nil, "未注明条件不显示")
expect(PlanCondition.label(from: "All plans") == nil && PlanCondition.label(from: "All Antigravity quotas; Carbon for paid Pro, Hydrogen for all") == nil, "全员不显示条件")
expect(PlanCondition.label(from: "Plus users") == "(仅Plus)", "仅Plus")
expect(PlanCondition.label(from: "All Plus, Pro, and Business users") == "(Plus以上)", "Plus以上")
expect(PlanCondition.label(from: "Everyone on Go, Plus, Pro, and Business plans") == "(Go以上)", "Go以上")
expect(PlanCondition.label(from: "Pro 500 users") == "(Pro 500)", "Pro 500")
expect(PlanCondition.label(from: "Pro and Ultra users") == "(Pro以上)", "Pro以上")
expect(PlanCondition.label(from: "All paid plans") == "(付费套餐)" && PlanCondition.label(from: "Paid plans") == "(付费套餐)", "付费套餐")
expect(PlanCondition.label(from: "Problem fixed, propagation soon") == nil, "不误匹配 Pro 子串")
expect(PlanCondition.label(from: "pro   500 users") == "(Pro 500)", "兼容多空格 Pro 500")
expect(PlanCondition.label(from: "仅Pro用户") == "(Pro以上)", "中英文相邻边界匹配 Pro")
expect(PlanCondition.label(from: "Business seats") == "(Business)", "Business")
do {
  let t = Beijing.parse("2026-12-28T00:00:00Z")!
  var dupFeed = Feed(
    events: [
      Notice(kind: .auto, status: .confirmed, published: t, deadline: false, approximate: false, scope: "Plus users"),
      Notice(kind: .auto, status: .confirmed, published: t, deadline: false, approximate: false, actionHint: "点帽子重置"),
    ],
    delayed: false)
  dupFeed.sort()
  expect(dupFeed.events.first?.scope == "Plus users" && dupFeed.events.first?.actionHint == "点帽子重置", "排序合并同键元数据不互相覆盖")
}
do {
  var badForecastCache = Cache(feed: sample, success: night)
  badForecastCache.forecastLastReset = Notice(
    kind: .auto, status: .confirmed, published: Date(timeIntervalSince1970: 999_999_999_999),
    deadline: false, approximate: false)
  expect(store.save(badForecastCache, "bad_lr.json"), "保存异常 forecastLastReset 缓存")
  let badLRStore = Storage(temp.appendingPathComponent("lr_test"))
  try FileManager.default.createDirectory(at: badLRStore.root, withIntermediateDirectories: true)
  try Data(contentsOf: temp.appendingPathComponent("bad_lr.json")).write(to: badLRStore.root.appendingPathComponent("state.json"))
  expect(badLRStore.load().forecastLastReset == nil, "读取时剔除异常日期 forecastLastReset")
}
let condFeedHtml = Data(
  #"<html><script type="application/json" id="initial-summary">{"summary":{"history":[{"type":"global_reset","status":"announced","state":"announced","audience":"All Plus, Pro, and Business users","timeKind":"deadline","expectedEnd":"2026-12-28T00:00:00Z","publishedAt":"2026-12-27T01:21:52Z"}]}}</script></html>"#.utf8)
let condFeed = Feed.parse(condFeedHtml)!
expect(condFeed.events[0].conditionLabel == "(Plus以上)", "Codex 解析套餐条件")
let condSnap = Snapshot(Cache(feed: condFeed), night)
expect(SummaryLine(auto: true, day: nil, data: condSnap).condition == "(Plus以上)", "预告汇总携带条件")
expect(SummaryLine(auto: true, day: day("2026-12-28"), data: condSnap).condition == "(Plus以上)", "记录汇总携带条件")
let xmas = GeminiNotice(
  published: Beijing.parse("2026-12-24T22:51:24Z")!, kind: .reset,
  title: "Santa is in town with gifts, resetting Gemini quota on Antigravity", scope: "Gemini", author: "@_mohansolo")
expect(xmas.historyValue(now: day("2026-12-26").midnight) == "06:51   点帽子重置", "圣诞帽主动重置显示操作文案")
expect(ResetAction.label(title: "Reset button pressed", kind: .auto) == nil, "不误判作者自己的按钮表述")
expect(ResetAction.label(title: "Click the Santa hat to reset", kind: .card) == nil, "Codex 重置卡除外")
var manualNotice = condFeed.events[0]
manualNotice.actionHint = "点帽子重置"
expect(manualNotice.history(day("2026-12-29").midnight) == "08:00   点帽子重置", "主动操作非卡重置替换已重置")
expect(Span.width == 344 && Span.week.height == 210 && Span.month.height == 322, "新版窗口尺寸")
let cg2560 = CGRect(x: 0, y: 0, width: 2560, height: 1440)
expect(
  WidgetMetrics.widgetWidth(
    from: [
      CGRect(x: 8, y: 38, width: 180, height: 180),
      CGRect(x: 188, y: 38, width: 180, height: 180),
    ],
    on: cg2560, visibleWidth: 2560) == 344, "双小组件含缝隙实测宽度")
expect(
  WidgetMetrics.widgetWidth(
    from: [CGRect(x: 8, y: 38, width: 360, height: 180)],
    on: cg2560, visibleWidth: 2560) == 344, "中号小组件实测宽度")
expect(
  WidgetMetrics.widgetWidth(
    from: [CGRect(x: 8, y: 38, width: 180, height: 180)],
    on: cg2560, visibleWidth: 2560) == 344, "单小组件推算宽度")
expect(
  WidgetMetrics.widgetWidth(
    from: [
      CGRect(x: 8, y: 38, width: 160, height: 160),
      CGRect(x: 172, y: 38, width: 160, height: 160),
    ],
    on: CGRect(x: 0, y: 0, width: 1440, height: 900), visibleWidth: 1440) == 310, "小尺寸小组件自适应宽度")
expect(
  WidgetMetrics.widgetWidth(from: [], on: CGRect(x: 0, y: 0, width: 1024, height: 665), visibleWidth: 1024) == 307,
  "无小组件小屏按比例收缩")
expect(
  WidgetMetrics.widgetWidth(from: [], on: CGRect(x: 0, y: 0, width: 900, height: 600), visibleWidth: 900) == 270,
  "极小屏避免占半屏")
expect(
  WidgetMetrics.widgetWidth(from: [], on: cg2560, visibleWidth: 2560) == 344,
  "无小组件大屏回退标准中号")
var docked = Position(x: 2150, top: 1406, locked: false)
let main = CGRect(x: 0, y: 0, width: 2560, height: 1410)
docked.adoptCompactWidth(on: main)
expect(docked.x == 2196 && docked.top == 1406, "保留旧版右侧间距")
docked.adoptCompactWidth(on: main)
expect(docked.x == 2196, "多次启动不漂移")
var fixed = Position(x: 2150, top: 1406, locked: true)
fixed.adoptCompactWidth(on: main)
expect(fixed.x == 2150 && fixed.locked, "锁定位置不变")
let old = try JSONDecoder().decode(
  Position.self, from: Data(#"{"x":42,"top":1215,"locked":false,"savedWidth":273}"#.utf8))
expect(old.x == 42 && old.top == 1215 && old.deeper == nil, "兼容旧版位置设置")
var adjusted = old
adjusted.deeper = true
expect(store.save(adjusted, "contrast.json"), "保存背景偏好")
let recovered: Position? = store.read("contrast.json")
expect(recovered?.deeper == true && recovered?.x == old.x, "加深背景重启后保持")
let record = SummaryLine(auto: true, day: monday, data: Snapshot(cache, cutoff))
expect(record.title == "自动重置" && record.value == "08:00   已重置", "SwiftUI 记录")
let vm = CalendarModel(ui, Snapshot(cache, night))
let scene = CalendarRoot(model: vm)
expect(scene.pageTitle == "退出日历", "退出标题")
ui.navigate(.main)
vm.render(ui, Snapshot(cache, night))
expect(scene.ui.isHome && scene.grid.title == "2026年12月", "状态绑定")
let surface = vm.makeSurface()
if #available(macOS 26.0, *) {
  let actual = surface.glass as! NSGlassEffectView
  surface.apply(
    deeper: false, reduceTransparency: false, increaseContrast: false, reduceMotion: false)
  func currentShade() -> CGFloat { surface.dimming?.layer?.backgroundColor?.alpha ?? -1 }
  let originalHost = surface.host
  expect(
    CalendarGlass.corner == 27 && CalendarGlass.tintAlpha == 0.38
      && CalendarGlass.extraTintAlpha == 0.56
      && CalendarGlass.normalShade == 0.34 && CalendarGlass.extraShade == 0.54
      && CalendarGlass.clearVariant == 11, "泡泡高透玻璃参数")
  surface.apply(
    deeper: false, reduceTransparency: false, increaseContrast: false, reduceMotion: false)
  expect(
    surface.subviews.count == 3 && surface.subviews.first === surface.dimming
      && surface.subviews[1] === actual && surface.subviews.last === originalHost
      && !surface.isOpaque,
    "默认轻量衬底位于泡泡玻璃下方")
  expect(abs(currentShade() - CalendarGlass.normalShade) < 0.001, "默认衬底强度")
  expect(
    actual.appearance?.name == .darkAqua && originalHost.appearance?.name == .darkAqua,
    "玻璃与文字统一使用深色外观")
  expect(actual.alphaValue == 1 && originalHost.alphaValue == 1, "玻璃和前景均保持 100% 不透明度")
  expect(
    abs((actual.tintColor?.alphaComponent ?? -1) - CalendarGlass.tintAlpha) < 0.001
      && surface.host.isOpaque == false, "轻量暗色 tintColor 且前景无底色")
  expect(actual.cornerRadius == 27, "圆角")
  expect(actual.contentView == nil && actual.layer?.mask == nil, "前景独立于光学透镜上方")
  if let v = CalendarGlass.currentVariant(of: actual) {
    expect(v == CalendarGlass.clearVariant, "泡泡高透变体")
  } else {
    expect(actual.style == .clear, "公开透明材质回退")
  }
  surface.setFrameSize(CGSize(width: Span.width, height: Span.week.height))
  expect(surface.bounds == actual.frame && surface.dimming?.frame == surface.bounds, "收起时玻璃与衬底跟随容器")
  surface.setFrameSize(CGSize(width: Span.width, height: Span.month.height))
  expect(
    surface.bounds == actual.frame && surface.dimming?.frame == surface.bounds
      && surface.host.frame == surface.bounds, "展开时玻璃、衬底与前景同步")
  if #available(macOS 27.0, *) { expect(actual.effectIsInteractive, "原生交互反馈") }
  surface.apply(
    deeper: true, reduceTransparency: false, increaseContrast: false, reduceMotion: false)
  expect(surface.subviews.count == 3 && surface.subviews.first === surface.dimming, "加深仅在玻璃下方")
  expect(abs(currentShade() - CalendarGlass.extraShade) < 0.001, "加深衬底强度")
  expect(
    abs((actual.tintColor?.alphaComponent ?? -1) - CalendarGlass.extraTintAlpha) < 0.001,
    "加深玻璃本体暗色 tint")
  expect(surface.dimming?.layer?.cornerRadius == 27 && surface.dimming?.layer?.cornerCurve == .continuous, "衬底圆角对齐")
  expect(surface.host === originalHost, "切换时复用宿主")
  expect(actual.appearance?.name == .darkAqua, "加深保持深色外观")
  if let v = CalendarGlass.currentVariant(of: actual) {
    expect(v == CalendarGlass.clearVariant, "加深保持泡泡高透变体")
  }
  surface.apply(deeper: true, reduceTransparency: true, increaseContrast: false, reduceMotion: true)
  expect(
    actual.style == .regular && surface.dimming?.layer?.backgroundColor?.alpha == 1
      && actual.alphaValue == 1 && actual.tintColor == nil, "减少透明度")
  if let v = CalendarGlass.currentVariant(of: actual) {
    expect(v == CalendarGlass.regularVariant, "辅助模式切回常规变体")
  }
  expect(actual.appearance == nil && originalHost.appearance == nil, "不透明面板跟随系统外观")
  if #available(macOS 27.0, *) { expect(!actual.effectIsInteractive, "减弱动态效果") }
  surface.apply(
    deeper: true, reduceTransparency: false, increaseContrast: true, reduceMotion: false)
  expect(
    actual.style == .regular && surface.dimming == nil && actual.appearance == nil
      && actual.alphaValue == 1 && actual.tintColor == nil, "增强对比度优先使用系统外观")
  surface.apply(
    deeper: false, reduceTransparency: false, increaseContrast: false, reduceMotion: false)
  expect(
    abs(currentShade() - CalendarGlass.normalShade) < 0.001 && actual.appearance?.name == .darkAqua
      && actual.alphaValue == 1
      && abs((actual.tintColor?.alphaComponent ?? -1) - CalendarGlass.tintAlpha) < 0.001,
    "退出辅助模式后自动恢复泡泡轻暗玻璃")
  if let v = CalendarGlass.currentVariant(of: actual) {
    expect(v == CalendarGlass.clearVariant, "恢复泡泡高透变体")
  } else {
    expect(actual.style == .clear, "公开透明材质恢复")
  }
  expect(surface.subviews.count == 3 && surface.subviews.last === originalHost, "恢复后无多余图层")
}
expect(surface.frame.size == CGSize(width: 344, height: 322), "月历面板")
let container = vm.makeContainer()
expect(container.isFlipped && container.subviews.first is CalendarSurface, "顶部锚定容器")
do {
  let tracker = PointingHandTracker.shared
  tracker.clearAll()
  final class Token {}
  let tokenA = Token()
  let tokenB = Token()
  let a = ObjectIdentifier(tokenA)
  let b = ObjectIdentifier(tokenB)
  let hoverA = UUID()
  let hoverB = UUID()
  tracker.enter(a)
  tracker.enter(b)
  tracker.leave(a)
  expect(tracker.wantsHand, "相邻按钮滑移时不提前退出小手")
  tracker.leave(b)
  expect(!tracker.wantsHand, "全部离开视图后恢复箭头")
  tracker.setHover(hoverA, hovering: true)
  tracker.setHover(hoverB, hovering: true)
  tracker.setHover(hoverA, hovering: false)
  expect(tracker.wantsHand, "SwiftUI 相邻悬停切换保持小手")
  tracker.isDragging = true
  expect(!tracker.wantsHand, "拖拽标题栏时让位抓手光标")
  tracker.isDragging = false
  expect(tracker.wantsHand, "拖拽结束且仍在按钮上时恢复小手")
  tracker.clearAll()
  expect(!tracker.wantsHand, "清空追踪后恢复箭头")
  let hidden = NSWindow(
    contentRect: NSRect(x: -5000, y: -5000, width: 100, height: 100),
    styleMask: .borderless, backing: .buffered, defer: false)
  tracker.hostWindow = hidden
  tracker.enter(a)
  tracker.setHover(hoverA, hovering: true)
  expect(!tracker.wantsHand, "面板隐藏时不抢占其他应用鼠标光标")
  tracker.hostWindow = nil
  tracker.clearAll()
}
do {
  var spanUI = ScreenState()
  spanUI.span = .week
  let spanVM = CalendarModel(spanUI, Snapshot(cache, night))
  spanUI.span = .month
  spanVM.animateSpan(to: spanUI, Snapshot(cache, night)) {}
  expect(spanVM.animatingSpan && spanVM.gridSpan == .month, "展开动画期间保持月历网格挂载")
  spanVM.cancelSpan()
  expect(!spanVM.animatingSpan && spanVM.expansion == 1 && spanVM.currentHeight == 322, "取消展开动画直接落到目标高度")
}
try drawScenes(URL(fileURLWithPath: "build/Previews"), sample)
print("通过 \(checks) 项断言，生成 14 张 SwiftUI 排版样图。")
