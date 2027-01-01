import ImageIO
import SwiftUI

// SwiftUI ImageRenderer omits AppKit-backed controls. Annotate their state for offline review.
private struct StaticSwitch: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Text(configuration.isOn ? "开" : "关").font(.system(size: 11, weight: .regular))
      .foregroundStyle(configuration.isOn ? Accent.ink : .white)
      .frame(width: 39, height: 19).background(
        Capsule().fill(configuration.isOn ? Accent.sky : Accent.ink.opacity(0.28)))
  }
}
// Test the foreground separately: a panel-wide tint or gradient obscures the native lens.
@MainActor private func checkTransparency(_ image: CGImage, _ name: String, maxAlpha: UInt8 = 0) {
  let w = image.width
  let h = image.height
  let buffer = CGContext(
    data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
  buffer.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
  let pixels = buffer.data!.assumingMemoryBound(to: UInt8.self)
  var transparent = 0
  for i in stride(from: 3, to: w * h * 4, by: 4) where pixels[i] <= maxAlpha { transparent += 1 }
  let pct = transparent * 100 / (w * h)
  let minPct = (name == "08-menu" || name == "13-menu-month") ? 40 : 60
  expect(pct > minPct && pct < 99, "独立前景透明区域 \(name) (\(pct)%)")
  expect(pixels[(h / 2 * w + 6) * 4 + 3] == 0, "边缘未覆盖 " + name)
}
@MainActor func drawScenes(_ path: URL, _ example: Feed) throws {
  try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
  let now = Beijing.parse("2026-12-30T10:33:00+08:00")!
  let sunday = Beijing.parse("2026-12-27T21:00:00+08:00")!
  var historic = [Notice]()
  for value in [
    "10-26", "10-28", "10-31", "11-13", "11-25", "11-26", "12-02", "12-03", "12-12", "12-20",
    "12-26", "12-27", "12-28", "12-29", "12-30",
  ] {
    let date = Day("2026-\(value)")!
    let isCard = value == "10-31" || value.hasPrefix("11")
    historic.append(
      Notice(
        kind: isCard ? .card : .auto, status: .confirmed, published: date.midnight,
        deadline: false, approximate: false))
  }
  let history = Feed(events: historic, delayed: false)
  let selected = Day("2026-12-28")!
  func render(_ name: String, _ page: Page, _ span: Span, _ feed: Feed, _ date: Date) throws {
    var ui = ScreenState(page: page, span: span, startup: true)
    ui.deeper = name.hasPrefix("12")
    let data = Snapshot(Cache(feed: feed), date)
    let model = CalendarModel(ui, data)
    let light = ["01-week", "02-month", "04-precision", "08-menu", "12-deeper"].contains(name)
    // Desktop compositing and platform switches are verified in the live panel.
    let foreground = CalendarRoot(model: model).toggleStyle(StaticSwitch())
      .environment(\.colorScheme, .dark)
      .environment(\.pointingHandEnabled, false)
      .environment(\.nativeGlassEnabled, false)
      .frame(width: CGFloat(Span.width), height: CGFloat(span.height))
    let isolated = ImageRenderer(content: foreground)
    isolated.scale = 2
    checkTransparency(isolated.cgImage!, name, maxAlpha: page == .settings ? 80 : 0)
    let view = foreground.background {
      let rect = RoundedRectangle(cornerRadius: CalendarGlass.corner, style: .continuous)
      let colors =
        light
        ? [Color(red: 0.49, green: 0.68, blue: 0.85), Color(red: 0.27, green: 0.55, blue: 0.61)]
        : [Color(red: 0.03, green: 0.13, blue: 0.28), Color(red: 0.12, green: 0.5, blue: 0.8)]
      rect.fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
      rect.fill(Color.black.opacity(ui.deeper ? CalendarGlass.extraShade : CalendarGlass.normalShade))
      rect.fill(Color.black.opacity(ui.deeper ? CalendarGlass.extraTintAlpha * 0.45 : CalendarGlass.tintAlpha * 0.45))
    }
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    let image = renderer.cgImage!
    expect(image.width == Span.width * 2 && image.height == span.height * 2, "SwiftUI 尺寸 " + name)
    let dest = CGImageDestinationCreateWithURL(
      path.appendingPathComponent(name + ".png") as CFURL,
      "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    precondition(CGImageDestinationFinalize(dest))
  }
  try render("01-week", .main, .week, history, now)
  try render("02-month", .main, .month, history, now)
  try render("03-history", .history(selected), .week, history, now)
  var sample = example
  sample.delayed = false
  try render("04-precision", .main, .week, sample, sunday)
  var range = sample
  range.events[0].deadline = false
  range.events[0].dayOnly = true
  range.events[0].start = Beijing.parse("2026-12-29T16:00:00+08:00")
  range.events[0].end = Beijing.parse("2026-12-30T16:00:00+08:00")
  try render("05-dates", .main, .week, range, now)
  var both = sample
  var card = sample.events[0]
  card.kind = .card
  card.end = sunday.addingTimeInterval(3600)
  both.events.insert(card, at: 0)
  try render("06-card", .main, .week, both, sunday)
  try render("07-issued", .main, .week, both, sunday.addingTimeInterval(7200))
  try render("08-menu", .settings, .week, sample, sunday)
  try render("09-exit", .exit, .week, sample, sunday)
  try render("10-six-rows", .browse(Day("2026-11-01")!), .month, history, now)
  try render("11-history-month", .history(selected), .month, history, now)
  try render("12-deeper", .main, .week, history, now)
  try render("13-menu-month", .settings, .month, history, now)
  range.events[0].dayOnly = false
  range.events[0].approximate = true
  try render("14-long", .main, .week, range, now)
}
