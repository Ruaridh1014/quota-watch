import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Timeline Entries & Providers

struct SmallWeekEntry: TimelineEntry {
  let date: Date
  let data: WidgetSnapshotData
  let provider: Provider
  let showGeminiLimits: Bool
}

struct DualMediumEntry: TimelineEntry {
  let date: Date
  let data: WidgetSnapshotData
  let showGeminiLimits: Bool
}

struct WeekMediumEntry: TimelineEntry {
  let date: Date
  let data: WidgetSnapshotData
  let showGeminiLimits: Bool
}

struct SmallWeekProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> SmallWeekEntry {
    SmallWeekEntry(date: Date(), data: .placeholder(), provider: .codex, showGeminiLimits: false)
  }

  func snapshot(for configuration: SmallWidgetConfigIntent, in context: Context) async -> SmallWeekEntry {
    let now = Date()
    let data = context.isPreview ? .placeholder(now: now) : WidgetStore.loadCached(now: now)
    return SmallWeekEntry(
      date: now,
      data: data,
      provider: configuration.provider.provider,
      showGeminiLimits: configuration.showGeminiLimits)
  }

  func timeline(for configuration: SmallWidgetConfigIntent, in context: Context) async -> Timeline<SmallWeekEntry> {
    let now = Date()
    let data = await WidgetStore.fetchLatest(now: now)
    let entry = SmallWeekEntry(
      date: now,
      data: data,
      provider: configuration.provider.provider,
      showGeminiLimits: configuration.showGeminiLimits)
    return Timeline(entries: [entry], policy: .after(Beijing.next(now)))
  }
}

struct DualMediumProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> DualMediumEntry {
    DualMediumEntry(date: Date(), data: .placeholder(), showGeminiLimits: false)
  }

  func snapshot(for configuration: DualWidgetConfigIntent, in context: Context) async -> DualMediumEntry {
    let now = Date()
    let data = context.isPreview ? .placeholder(now: now) : WidgetStore.loadCached(now: now)
    return DualMediumEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
  }

  func timeline(for configuration: DualWidgetConfigIntent, in context: Context) async -> Timeline<DualMediumEntry> {
    let now = Date()
    let data = await WidgetStore.fetchLatest(now: now)
    let entry = DualMediumEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
    return Timeline(entries: [entry], policy: .after(Beijing.next(now)))
  }
}

struct WeekMediumProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> WeekMediumEntry {
    WeekMediumEntry(date: Date(), data: .placeholder(), showGeminiLimits: false)
  }

  func snapshot(for configuration: WeekWidgetConfigIntent, in context: Context) async -> WeekMediumEntry {
    let now = Date()
    let data = context.isPreview ? .placeholder(now: now, weekProvider: WidgetStore.currentWeekProvider()) : WidgetStore.loadCached(now: now)
    return WeekMediumEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
  }

  func timeline(for configuration: WeekWidgetConfigIntent, in context: Context) async -> Timeline<WeekMediumEntry> {
    let now = Date()
    let data = await WidgetStore.fetchLatest(now: now)
    let entry = WeekMediumEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
    return Timeline(entries: [entry], policy: .after(Beijing.next(now)))
  }
}

// MARK: - Helpers

private func dayMarks(
  day: Day,
  provider: Provider,
  data: WidgetSnapshotData,
  showGeminiLimits: Bool
) -> (primary: Bool, secondary: Bool) {
  if provider == .codex {
    return (data.codexDays.contains(day), data.codexCardDays.contains(day))
  }
  return (data.geminiResetDays.contains(day), showGeminiLimits && data.geminiLimitDays.contains(day))
}

private let weekdayLabels = ["一", "二", "三", "四", "五", "六", "日"]

// MARK: - S3: 1×1 Small Widget with 7-Day Mini Strip

struct SmallWeekWidgetView: View {
  let entry: SmallWeekEntry
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let provider = entry.provider
    let grid = Grid(.main, entry.data.today, .week)
    let hasNext = entry.data.hasUpcoming(for: provider)

    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 6) {
        WidgetBrandMark(
          provider: provider,
          color: WidgetPalette.accent(provider, scheme),
          size: 13.5,
          lineWidth: 1.35)
        Text(provider.title)
          .font(.system(size: 12.5, weight: .semibold))
          .foregroundStyle(WidgetPalette.primary(scheme))
        Spacer(minLength: 2)
        Text("\(entry.data.today.month)月")
          .font(.system(size: 10.5, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(WidgetPalette.secondary(scheme))
      }

      Spacer(minLength: 6)

      VStack(alignment: .leading, spacing: 2) {
        Text(hasNext ? "下次重置 · 北京时间" : "当前无新预告")
          .font(.system(size: 10, weight: .medium))
          .foregroundStyle(WidgetPalette.secondary(scheme))
        Text(entry.data.upcomingTitle(for: provider, compact: true))
          .font(.system(size: hasNext ? 18 : 15, weight: hasNext ? .semibold : .medium))
          .tracking(hasNext ? -0.3 : -0.1)
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.72)
          .foregroundStyle(WidgetPalette.primary(scheme))
      }

      Spacer(minLength: 8)

      WidgetPalette.divider(scheme).frame(height: 0.6)
        .padding(.bottom, 6)

      HStack(spacing: 0) {
        ForEach(0..<7, id: \.self) { col in
          if let d = grid.day(col) {
            let isToday = d == entry.data.today
            let marks = dayMarks(
              day: d, provider: provider, data: entry.data, showGeminiLimits: entry.showGeminiLimits)
            VStack(spacing: 2) {
              Text(weekdayLabels[col])
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(WidgetPalette.secondary(scheme))
              ZStack {
                if isToday {
                  Circle()
                    .fill(scheme == .dark ? WidgetPalette.pearl : WidgetPalette.skyLight)
                    .frame(width: 17, height: 17)
                }
                Text("\(d.day)")
                  .font(.system(size: 9.5, weight: isToday ? .bold : .medium))
                  .monospacedDigit()
                  .foregroundStyle(
                    isToday
                      ? (scheme == .dark ? WidgetPalette.ink : .white)
                      : WidgetPalette.primary(scheme))
              }
              .frame(height: 17)
              HStack(spacing: 1.5) {
                if marks.primary {
                  WidgetBrandMark(
                    provider: provider,
                    color: WidgetPalette.accent(provider, scheme),
                    size: 5.0,
                    lineWidth: 0.75)
                }
                if marks.secondary {
                  WidgetBrandMark(
                    provider: provider,
                    color: provider == .codex
                      ? WidgetPalette.cardAccent(scheme)
                      : WidgetPalette.accent(.gemini, scheme),
                    size: 4.8,
                    outlined: provider == .gemini,
                    lineWidth: 0.75)
                }
              }
              .frame(height: 5.5)
            }
            .frame(maxWidth: .infinity)
          }
        }
      }
    }
    .padding(13)
    .containerBackground(for: .widget) {
      Rectangle().fill(.clear)
    }
  }
}

// MARK: - M1: 2×1 Medium Dual Side-by-Side Widget

struct DualMediumWidgetView: View {
  let entry: DualMediumEntry
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    HStack(spacing: 13) {
      pane(.codex, tag: "自动")
      WidgetPalette.divider(scheme)
        .frame(width: 0.75)
        .padding(.vertical, 2)
      pane(.gemini, tag: "福利")
    }
    .padding(14)
    .containerBackground(for: .widget) {
      Rectangle().fill(.clear)
    }
  }

  private func pane(_ provider: Provider, tag: String) -> some View {
    let hasNext = entry.data.hasUpcoming(for: provider)
    return VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 5.5) {
        WidgetBrandMark(
          provider: provider,
          color: WidgetPalette.accent(provider, scheme),
          size: 13.5,
          lineWidth: 1.35)
        Text(provider.title)
          .font(.system(size: 12.5, weight: .semibold))
          .foregroundStyle(WidgetPalette.primary(scheme))
        Spacer(minLength: 2)
        Text(tag)
          .font(.system(size: 9.5, weight: .medium))
          .foregroundStyle(WidgetPalette.secondary(scheme))
          .padding(.horizontal, 6)
          .padding(.vertical, 2)
          .background(WidgetPalette.pillFill(scheme), in: Capsule())
          .overlay(Capsule().strokeBorder(WidgetPalette.pillStroke(scheme), lineWidth: 0.5))
      }

      Spacer(minLength: 6)

      HStack(alignment: .center, spacing: 6) {
        VStack(alignment: .leading, spacing: 3) {
          Text(hasNext ? "下次重置" : "当前无新预告")
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(WidgetPalette.secondary(scheme))
          Text(entry.data.upcomingTitle(for: provider, compact: true))
            .font(.system(size: hasNext ? 18 : 15.5, weight: hasNext ? .semibold : .medium))
            .tracking(hasNext ? -0.3 : -0.1)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.68)
            .foregroundStyle(WidgetPalette.primary(scheme))
          Text(entry.data.lastText(for: provider))
            .font(.system(size: 10.5, weight: .regular))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(WidgetPalette.secondary(scheme))
            .padding(.top, 1)
        }
        Spacer(minLength: 0)
        WidgetMiniLeaf(
          provider: provider,
          monthLabel: entry.data.leafMonth(for: provider),
          dayLabel: entry.data.leafDay(for: provider),
          width: 44,
          height: 42)
      }

      Spacer(minLength: 4)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

// MARK: - M2: 2×1 Medium Interactive Switchable Week Widget

struct WeekMediumWidgetView: View {
  let entry: WeekMediumEntry
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let provider = entry.data.weekProvider
    let grid = Grid(.main, entry.data.today, .week)
    let hasNext = entry.data.hasUpcoming(for: provider)

    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Button(intent: SwitchWeekProviderIntent()) {
          HStack(spacing: 2) {
            switcherSegment(.codex, selected: provider == .codex)
            switcherSegment(.gemini, selected: provider == .gemini)
          }
          .padding(2)
          .background(
            Capsule().fill((scheme == .dark ? Color.black : Color.primary).opacity(scheme == .dark ? 0.24 : 0.08))
          )
          .overlay(Capsule().strokeBorder(WidgetPalette.pillStroke(scheme), lineWidth: 0.6))
        }
        .buttonStyle(.plain)

        Text(grid.title)
          .font(.system(size: 12.5, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(WidgetPalette.primary(scheme))

        Spacer()

        Text("UTC+8 · 15分钟")
          .font(.system(size: 10.5, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(WidgetPalette.secondary(scheme))
      }

      Spacer(minLength: 4)

      HStack(alignment: .center, spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Text(hasNext ? "下次重置 · 北京时间" : "当前无新预告")
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(WidgetPalette.secondary(scheme))
          Text(entry.data.upcomingTitle(for: provider, compact: false))
            .font(.system(size: hasNext ? 19 : 15.5, weight: hasNext ? .semibold : .medium))
            .tracking(hasNext ? -0.3 : -0.1)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(WidgetPalette.primary(scheme))
        }
        Spacer(minLength: 4)
        WidgetMiniLeaf(
          provider: provider,
          monthLabel: entry.data.leafMonth(for: provider),
          dayLabel: entry.data.leafDay(for: provider),
          width: 44,
          height: 39)
      }

      Spacer(minLength: 5)

      WidgetPalette.divider(scheme).frame(height: 0.6)
        .padding(.bottom, 6)

      HStack(spacing: 0) {
        ForEach(0..<7, id: \.self) { col in
          if let d = grid.day(col) {
            let isToday = d == entry.data.today
            let marks = dayMarks(
              day: d, provider: provider, data: entry.data, showGeminiLimits: entry.showGeminiLimits)
            VStack(spacing: 2.5) {
              Text(weekdayLabels[col])
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(WidgetPalette.secondary(scheme))
              ZStack {
                if isToday {
                  Circle()
                    .fill(scheme == .dark ? WidgetPalette.pearl : WidgetPalette.skyLight)
                    .frame(width: 24, height: 24)
                }
                Text("\(d.day)")
                  .font(.system(size: 13, weight: isToday ? .semibold : .regular))
                  .monospacedDigit()
                  .foregroundStyle(
                    isToday
                      ? (scheme == .dark ? WidgetPalette.ink : .white)
                      : WidgetPalette.primary(scheme))
              }
              .frame(height: 24)
              HStack(spacing: 2) {
                if marks.primary {
                  WidgetBrandMark(
                    provider: provider,
                    color: WidgetPalette.accent(provider, scheme),
                    size: 6.2,
                    lineWidth: 0.9)
                }
                if marks.secondary {
                  WidgetBrandMark(
                    provider: provider,
                    color: provider == .codex
                      ? WidgetPalette.cardAccent(scheme)
                      : WidgetPalette.accent(.gemini, scheme),
                    size: 6.0,
                    outlined: provider == .gemini,
                    lineWidth: 0.9)
                }
              }
              .frame(height: 6.8)
            }
            .frame(maxWidth: .infinity)
          }
        }
      }
    }
    .padding(14)
    .containerBackground(for: .widget) {
      Rectangle().fill(.clear)
    }
  }

  private func switcherSegment(_ provider: Provider, selected: Bool) -> some View {
    let color: Color =
      selected
      ? WidgetPalette.accent(provider, scheme)
      : (scheme == .dark ? Color.white : Color.primary).opacity(0.55)
    return ZStack {
      if selected {
        Capsule()
          .fill(scheme == .dark ? Color.white.opacity(0.24) : Color.white.opacity(0.92))
      }
      WidgetBrandMark(provider: provider, color: color, size: 11.5, lineWidth: 1.2)
    }
    .frame(width: 23, height: 19)
  }
}

// MARK: - Widget Definitions & Bundle

struct QuotaSmallWeekWidget: Widget {
  let kind = "QuotaSmallWeekWidget"
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: SmallWidgetConfigIntent.self, provider: SmallWeekProvider()) { entry in
      SmallWeekWidgetView(entry: entry)
    }
    .configurationDisplayName("AI 额度重置 · 周历")
    .description("1×1 小号：显示当前来源的下次重置预告与本周 7 天小点条。")
    .supportedFamilies([.systemSmall])
    .contentMarginsDisabled()
  }
}

struct QuotaDualMediumWidget: Widget {
  let kind = "QuotaDualMediumWidget"
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: DualWidgetConfigIntent.self, provider: DualMediumProvider()) { entry in
      DualMediumWidgetView(entry: entry)
    }
    .configurationDisplayName("AI 额度重置 · 双源并排")
    .description("横向 2×1 中号：左侧 Codex、右侧 Gemini，一眼同时查看两家重置状态。")
    .supportedFamilies([.systemMedium])
    .contentMarginsDisabled()
  }
}

struct QuotaWeekMediumWidget: Widget {
  let kind = "QuotaWeekMediumWidget"
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: WeekWidgetConfigIntent.self, provider: WeekMediumProvider()) { entry in
      WeekMediumWidgetView(entry: entry)
    }
    .configurationDisplayName("AI 额度重置 · 单源周历")
    .description("横向 2×1 中号：带本周 7 天日历条，点左上角可直接切换 Codex 与 Gemini。")
    .supportedFamilies([.systemMedium])
    .contentMarginsDisabled()
  }
}

@main
struct QuotaWatchWidgetBundle: WidgetBundle {
  var body: some Widget {
    QuotaSmallWeekWidget()
    QuotaDualMediumWidget()
    QuotaWeekMediumWidget()
  }
}
