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

struct LargeMonthEntry: TimelineEntry {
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
      date: now, data: data, provider: configuration.provider.provider,
      showGeminiLimits: configuration.showGeminiLimits)
  }
  func timeline(for configuration: SmallWidgetConfigIntent, in context: Context) async -> Timeline<SmallWeekEntry> {
    let now = Date()
    let data = await WidgetStore.fetchLatest(now: now)
    let entry = SmallWeekEntry(
      date: now, data: data, provider: configuration.provider.provider,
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
    let ui = WidgetStore.readUIState(now: now)
    let data = context.isPreview ? .placeholder(now: now, weekProvider: ui.weekProvider) : WidgetStore.loadCached(now: now)
    return WeekMediumEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
  }
  func timeline(for configuration: WeekWidgetConfigIntent, in context: Context) async -> Timeline<WeekMediumEntry> {
    let now = Date()
    let data = await WidgetStore.fetchLatest(now: now)
    let entry = WeekMediumEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
    return Timeline(entries: [entry], policy: .after(Beijing.next(now)))
  }
}

struct LargeMonthProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> LargeMonthEntry {
    LargeMonthEntry(date: Date(), data: .placeholder(), showGeminiLimits: false)
  }
  func snapshot(for configuration: LargeWidgetConfigIntent, in context: Context) async -> LargeMonthEntry {
    let now = Date()
    let data = context.isPreview ? .placeholder(now: now) : WidgetStore.loadCached(now: now)
    return LargeMonthEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
  }
  func timeline(for configuration: LargeWidgetConfigIntent, in context: Context) async -> Timeline<LargeMonthEntry> {
    let now = Date()
    let data = await WidgetStore.fetchLatest(now: now)
    let entry = LargeMonthEntry(date: now, data: data, showGeminiLimits: configuration.showGeminiLimits)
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

private extension View {
  func widgetGlassBackground() -> some View {
    self.containerBackground(for: .widget) {
      Rectangle().fill(.fill.tertiary)
    }
  }
}

private struct WidgetSwitcherPill: View {
  let active: Provider
  let scheme: ColorScheme
  var unreadCodex = false
  var unreadGemini = false
  var body: some View {
    HStack(spacing: 2) {
      segment(.codex)
      segment(.gemini)
    }
    .padding(2)
    .background(
      Capsule().fill((scheme == .dark ? Color.black : Color.primary).opacity(scheme == .dark ? 0.28 : 0.09))
    )
    .overlay(Capsule().strokeBorder(WidgetPalette.pillStroke(scheme), lineWidth: 0.6))
    .contentShape(Capsule())
  }
  private func segment(_ provider: Provider) -> some View {
    let selected = active == provider
    let alerting = (provider == .codex ? unreadCodex : unreadGemini) && !selected
    let tint = WidgetPalette.accent(provider, scheme)
    let color: Color =
      selected
      ? tint
      : alerting
        ? tint
        : (scheme == .dark ? Color.white : Color.primary).opacity(0.60)
    return ZStack {
      if selected {
        Capsule()
          .fill(scheme == .dark ? Color.white.opacity(0.26) : Color.white.opacity(0.95))
      } else if alerting {
        Capsule()
          .fill(tint.opacity(0.30))
          .overlay(Capsule().strokeBorder(tint.opacity(0.92), lineWidth: 1.0))
      }
      WidgetBrandMark(provider: provider, color: color, size: 12, lineWidth: 1.25)
        .widgetAccentable()
      if alerting {
        Circle()
          .fill(tint)
          .frame(width: 5, height: 5)
          .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 0.6))
          .offset(x: 7.5, y: -6)
          .widgetAccentable()
      }
    }
    .frame(width: 24, height: 20)
  }
}

// MARK: - S3: 1×1 Small Widget (Crisp Typography, Zero Truncation)

struct SmallWeekWidgetView: View {
  let entry: SmallWeekEntry
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let provider = entry.data.smallProvider
    let grid = Grid(.main, entry.data.today, .week)
    let hasNext = entry.data.hasUpcoming(for: provider)
    let selected = entry.data.selectedSmallDay

    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 5) {
        Button(intent: SwitchSmallProviderIntent()) {
          WidgetSwitcherPill(
            active: provider,
            scheme: scheme,
            unreadCodex: entry.data.unreadCodexSmall,
            unreadGemini: entry.data.unreadGeminiSmall)
        }
        .buttonStyle(.plain)
        Text("\(entry.data.today.month)月")
          .font(.system(size: 11.5, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(WidgetPalette.secondary(scheme))
        Spacer(minLength: 2)
        Button(intent: RefreshWidgetsIntent()) {
          Image(systemName: "arrow.clockwise")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(WidgetPalette.secondary(scheme))
            .frame(width: 22, height: 22)
            .background(WidgetPalette.pillFill(scheme), in: Circle())
        }
        .buttonStyle(.plain)
      }

      Spacer(minLength: 4)

      Button(intent: RefreshWidgetsIntent()) {
        VStack(alignment: .leading, spacing: 2.5) {
          if let selected {
            Text("\(selected.month)月\(selected.day)日")
              .font(.system(size: 11, weight: .medium))
              .monospacedDigit()
              .foregroundStyle(WidgetPalette.secondary(scheme))
            Text(entry.data.dayDetail(for: selected, provider: provider, showGeminiLimits: entry.showGeminiLimits).compact)
              .font(.system(size: 15.5, weight: .semibold))
              .monospacedDigit()
              .lineLimit(1)
              .minimumScaleFactor(0.8)
              .foregroundStyle(WidgetPalette.primary(scheme))
          } else {
            Text(entry.data.upcomingKicker(for: provider, compact: true))
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(
                entry.data.isCardOnlyHeadline(for: provider)
                  ? WidgetPalette.cardAccent(scheme)
                  : WidgetPalette.secondary(scheme))
            Text(entry.data.upcomingTitle(for: provider, compact: true))
              .font(.system(size: hasNext ? 18 : 16.5, weight: hasNext ? .bold : .semibold))
              .tracking(-0.2)
              .monospacedDigit()
              .lineLimit(1)
              .minimumScaleFactor(0.68)
              .foregroundStyle(WidgetPalette.primary(scheme))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      Spacer(minLength: 6)

      WidgetPalette.divider(scheme).frame(height: 0.65)
        .padding(.bottom, 5)

      HStack(spacing: 0) {
        ForEach(0..<7, id: \.self) { col in
          if let d = grid.day(col) {
            let isToday = d == entry.data.today
            let isSelected = selected == d
            let marks = dayMarks(
              day: d, provider: provider, data: entry.data, showGeminiLimits: entry.showGeminiLimits)
            Button(intent: SelectWidgetDayIntent(dayKey: d.key, target: "small")) {
              VStack(spacing: 2) {
                Text(grid.weekdayLabels[col])
                  .font(.system(size: 9.5, weight: .medium))
                  .foregroundStyle(WidgetPalette.secondary(scheme))
                ZStack {
                  if isToday {
                    Circle()
                      .fill(scheme == .dark ? WidgetPalette.pearl : WidgetPalette.skyLight)
                      .frame(width: 19, height: 19)
                      .widgetAccentable()
                  } else if isSelected {
                    Circle()
                      .fill((scheme == .dark ? Color.white : Color.primary).opacity(0.28))
                      .overlay(Circle().strokeBorder(WidgetPalette.accent(provider, scheme), lineWidth: 1.1))
                      .frame(width: 19, height: 19)
                  }
                  Text("\(d.day)")
                    .font(.system(size: 10.5, weight: isToday || isSelected ? .bold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(
                      isToday
                        ? (scheme == .dark ? WidgetPalette.ink : .white)
                        : WidgetPalette.primary(scheme))
                }
                .frame(height: 19)
                HStack(spacing: 1) {
                  if marks.primary {
                    WidgetBrandMark(
                      provider: provider, color: WidgetPalette.accent(provider, scheme),
                      size: 5.5, lineWidth: 0.85)
                      .widgetAccentable()
                  }
                  if marks.secondary {
                    WidgetBrandMark(
                      provider: provider,
                      color: provider == .codex ? WidgetPalette.cardAccent(scheme) : WidgetPalette.accent(.gemini, scheme),
                      size: 5.2, outlined: provider == .gemini, lineWidth: 0.85)
                      .widgetAccentable()
                  }
                }
                .frame(height: 6)
              }
              .frame(maxWidth: .infinity)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    .padding(12)
    .widgetGlassBackground()
  }
}

// MARK: - M1: 2×1 Medium Dual Side-by-Side (Crisp, Zero Truncation)

struct DualMediumWidgetView: View {
  let entry: DualMediumEntry
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    HStack(spacing: 13) {
      pane(.codex, tag: "自动", showingDetail: entry.data.dualCodexDetail)
      WidgetPalette.divider(scheme).frame(width: 0.75).padding(.vertical, 2)
      pane(.gemini, tag: "福利", showingDetail: entry.data.dualGeminiDetail)
    }
    .padding(14)
    .widgetGlassBackground()
  }

  private func pane(_ provider: Provider, tag: String, showingDetail: Bool) -> some View {
    let hasNext = entry.data.hasUpcoming(for: provider)
    return VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 5.5) {
        WidgetBrandMark(
          provider: provider, color: WidgetPalette.accent(provider, scheme),
          size: 14, lineWidth: 1.4)
          .widgetAccentable()
        Text(provider.title)
          .font(.system(size: 13.5, weight: .semibold))
          .foregroundStyle(WidgetPalette.primary(scheme))
        Spacer(minLength: 2)
        Button(intent: ToggleDualDetailIntent(side: provider.rawValue)) {
          Text(showingDetail ? "预告" : "记录")
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(WidgetPalette.primary(scheme).opacity(0.9))
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(WidgetPalette.pillFill(scheme), in: Capsule())
            .overlay(Capsule().strokeBorder(WidgetPalette.pillStroke(scheme), lineWidth: 0.55))
        }
        .buttonStyle(.plain)
      }

      Button(intent: ToggleDualDetailIntent(side: provider.rawValue)) {
        VStack(alignment: .leading, spacing: 0) {
          Spacer(minLength: 6)
          if showingDetail {
            VStack(alignment: .leading, spacing: 6) {
              Text("近期 · \(tag)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WidgetPalette.secondary(scheme))
              ForEach(Array(entry.data.recentLines(for: provider).enumerated()), id: \.offset) { _, line in
                Text(line)
                  .font(.system(size: 12.5, weight: .semibold))
                  .monospacedDigit()
                  .lineLimit(1)
                  .minimumScaleFactor(0.85)
                  .foregroundStyle(WidgetPalette.primary(scheme))
              }
            }
          } else {
            HStack(alignment: .center, spacing: 4) {
              VStack(alignment: .leading, spacing: 3.5) {
                Text(entry.data.upcomingKicker(for: provider, compact: true))
                  .font(.system(size: 11, weight: .medium))
                  .foregroundStyle(
                    entry.data.isCardOnlyHeadline(for: provider)
                      ? WidgetPalette.cardAccent(scheme)
                      : WidgetPalette.secondary(scheme))
                Text(entry.data.upcomingTitle(for: provider, compact: true))
                  .font(.system(size: hasNext ? 16 : 16.5, weight: .semibold))
                  .tracking(-0.2)
                  .monospacedDigit()
                  .lineLimit(1)
                  .minimumScaleFactor(0.65)
                  .foregroundStyle(WidgetPalette.primary(scheme))
                Text(
                  provider == .codex
                    ? (entry.data.secondaryCardNote() ?? entry.data.lastText(for: provider))
                    : entry.data.lastText(for: provider)
                )
                .font(.system(size: 10.5, weight: .medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .foregroundStyle(WidgetPalette.secondary(scheme))
              }
              Spacer(minLength: 2)
              WidgetMiniLeaf(
                provider: provider,
                monthLabel: entry.data.leafMonth(for: provider),
                dayLabel: entry.data.leafDay(for: provider),
                isCard: entry.data.isCardOnlyHeadline(for: provider),
                width: 40,
                height: 38)
            }
          }
          Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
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
    let selected = entry.data.selectedWeekDay

    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Button(intent: SwitchWeekProviderIntent()) {
          WidgetSwitcherPill(
            active: provider,
            scheme: scheme,
            unreadCodex: entry.data.unreadCodexWeek,
            unreadGemini: entry.data.unreadGeminiWeek)
        }
        .buttonStyle(.plain)

        Text(grid.title)
          .font(.system(size: 13.5, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(WidgetPalette.primary(scheme))

        Spacer()

        Button(intent: RefreshWidgetsIntent()) {
          Image(systemName: "arrow.clockwise")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(WidgetPalette.primary(scheme).opacity(0.88))
            .frame(width: 24, height: 24)
            .background(WidgetPalette.pillFill(scheme), in: Circle())
            .overlay(Circle().strokeBorder(WidgetPalette.pillStroke(scheme), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
      }

      Spacer(minLength: 3)

      HStack(alignment: .center, spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          if let selected {
            Text("\(selected.month)月\(selected.day)日记录")
              .font(.system(size: 11.5, weight: .medium))
              .monospacedDigit()
              .foregroundStyle(WidgetPalette.secondary(scheme))
            Text(entry.data.dayDetail(for: selected, provider: provider, showGeminiLimits: entry.showGeminiLimits).compact)
              .font(.system(size: 18, weight: .semibold))
              .monospacedDigit()
              .lineLimit(1)
              .minimumScaleFactor(0.8)
              .foregroundStyle(WidgetPalette.primary(scheme))
          } else {
            Text(entry.data.upcomingKicker(for: provider, compact: false))
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(
                entry.data.isCardOnlyHeadline(for: provider)
                  ? WidgetPalette.cardAccent(scheme)
                  : WidgetPalette.secondary(scheme))
            Text(entry.data.upcomingTitle(for: provider, compact: false))
              .font(.system(size: hasNext ? 20 : 16.5, weight: hasNext ? .bold : .semibold))
              .tracking(-0.2)
              .monospacedDigit()
              .lineLimit(1)
              .minimumScaleFactor(0.75)
              .foregroundStyle(WidgetPalette.primary(scheme))
          }
        }
        Spacer(minLength: 4)
        WidgetMiniLeaf(
          provider: provider,
          monthLabel: selected.map { "\($0.month)月" } ?? entry.data.leafMonth(for: provider),
          dayLabel: selected.map { String(format: "%02d", $0.day) } ?? entry.data.leafDay(for: provider),
          isCard: selected == nil && entry.data.isCardOnlyHeadline(for: provider),
          width: 44,
          height: 39)
      }

      Spacer(minLength: 5)

      WidgetPalette.divider(scheme).frame(height: 0.65)
        .padding(.bottom, 5)

      HStack(spacing: 0) {
        ForEach(0..<7, id: \.self) { col in
          if let d = grid.day(col) {
            let isToday = d == entry.data.today
            let isSelected = selected == d
            let marks = dayMarks(
              day: d, provider: provider, data: entry.data, showGeminiLimits: entry.showGeminiLimits)
            Button(intent: SelectWidgetDayIntent(dayKey: d.key, target: "week")) {
              VStack(spacing: 2.5) {
                Text(grid.weekdayLabels[col])
                  .font(.system(size: 10.5, weight: .medium))
                  .foregroundStyle(WidgetPalette.secondary(scheme))
                ZStack {
                  if isToday {
                    Circle()
                      .fill(scheme == .dark ? WidgetPalette.pearl : WidgetPalette.skyLight)
                      .frame(width: 25, height: 25)
                      .widgetAccentable()
                  } else if isSelected {
                    Circle()
                      .fill((scheme == .dark ? Color.white : Color.primary).opacity(0.28))
                      .overlay(Circle().strokeBorder(WidgetPalette.accent(provider, scheme), lineWidth: 1.2))
                      .frame(width: 25, height: 25)
                  }
                  Text("\(d.day)")
                    .font(.system(size: 13.5, weight: isToday || isSelected ? .semibold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(
                      isToday
                        ? (scheme == .dark ? WidgetPalette.ink : .white)
                        : WidgetPalette.primary(scheme))
                }
                .frame(height: 25)
                HStack(spacing: 2) {
                  if marks.primary {
                    WidgetBrandMark(
                      provider: provider, color: WidgetPalette.accent(provider, scheme),
                      size: 6.4, lineWidth: 0.95)
                      .widgetAccentable()
                  }
                  if marks.secondary {
                    WidgetBrandMark(
                      provider: provider,
                      color: provider == .codex ? WidgetPalette.cardAccent(scheme) : WidgetPalette.accent(.gemini, scheme),
                      size: 6.2, outlined: provider == .gemini, lineWidth: 0.95)
                      .widgetAccentable()
                  }
                }
                .frame(height: 7)
              }
              .frame(maxWidth: .infinity)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    .padding(14)
    .widgetGlassBackground()
  }
}

// MARK: - L1: 2×2 Large Interactive Full Month Calendar Widget

struct LargeMonthWidgetView: View {
  let entry: LargeMonthEntry
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let provider = entry.data.largeProvider
    let anchor = Day(key: Int(rc_shift(Int64(entry.data.today.key), 1, Int32(entry.data.largeMonthOffset))))
    let grid = Grid(.browse(anchor), entry.data.today, .month)
    let selected = entry.data.selectedLargeDay
    let hasNext = entry.data.hasUpcoming(for: provider)

    VStack(spacing: 0) {
      // Top toolbar: [ Codex | Gemini ]   2026年12月   今天  <  >  ↻
      HStack(spacing: 6) {
        Button(intent: SwitchLargeProviderIntent()) {
          WidgetSwitcherPill(
            active: provider,
            scheme: scheme,
            unreadCodex: entry.data.unreadCodexLarge,
            unreadGemini: entry.data.unreadGeminiLarge)
        }
        .buttonStyle(.plain)

        Text(grid.title)
          .font(.system(size: 14, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(WidgetPalette.primary(scheme))

        Spacer(minLength: 2)

        Button(intent: JumpLargeTodayIntent()) {
          Text("今天")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(WidgetPalette.primary(scheme))
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(WidgetPalette.pillFill(scheme), in: Capsule())
            .overlay(Capsule().strokeBorder(WidgetPalette.pillStroke(scheme), lineWidth: 0.55))
        }
        .buttonStyle(.plain)

        HStack(spacing: 2) {
          Button(intent: ShiftLargeMonthIntent(delta: -1)) {
            Image(systemName: "chevron.left")
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(WidgetPalette.primary(scheme))
              .frame(width: 24, height: 24)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          Button(intent: ShiftLargeMonthIntent(delta: 1)) {
            Image(systemName: "chevron.right")
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(WidgetPalette.primary(scheme))
              .frame(width: 24, height: 24)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
        }

        Button(intent: RefreshWidgetsIntent()) {
          Image(systemName: "arrow.clockwise")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(WidgetPalette.primary(scheme))
            .frame(width: 24, height: 24)
            .background(WidgetPalette.pillFill(scheme), in: Circle())
        }
        .buttonStyle(.plain)
      }
      .frame(height: 30)

      // Weekdays
      HStack(spacing: 0) {
        ForEach(0..<7, id: \.self) { col in
          Text(grid.weekdayLabels[col])
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(WidgetPalette.secondary(scheme))
            .frame(maxWidth: .infinity)
        }
      }
      .padding(.top, 8)
      .padding(.bottom, 4)

      // Full 5 or 6 row month grid
      VStack(spacing: 0) {
        ForEach(0..<grid.rows, id: \.self) { row in
          HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { col in
              if let d = grid.day(row * 7 + col) {
                let isToday = d == entry.data.today
                let isSelected = selected == d
                let outside = d.month != grid.anchor.month
                let marks = dayMarks(
                  day: d, provider: provider, data: entry.data, showGeminiLimits: entry.showGeminiLimits)
                Button(intent: SelectWidgetDayIntent(dayKey: d.key, target: "large")) {
                  ZStack {
                    if isToday {
                      Circle()
                        .fill(scheme == .dark ? WidgetPalette.pearl : WidgetPalette.skyLight)
                        .frame(width: 29, height: 29)
                        .widgetAccentable()
                    } else if isSelected {
                      Circle()
                        .fill((scheme == .dark ? Color.white : Color.primary).opacity(0.26))
                        .overlay(Circle().strokeBorder(WidgetPalette.accent(provider, scheme), lineWidth: 1.25))
                        .frame(width: 29, height: 29)
                    }
                    Text("\(d.day)")
                      .font(.system(size: 13.5, weight: isToday || isSelected ? .semibold : .medium))
                      .monospacedDigit()
                      .foregroundStyle(
                        isToday
                          ? (scheme == .dark ? WidgetPalette.ink : .white)
                          : WidgetPalette.primary(scheme).opacity(outside && !isSelected ? 0.50 : 1))
                      .offset(y: -3.5)
                    HStack(spacing: 2) {
                      if marks.primary {
                        WidgetBrandMark(
                          provider: provider, color: WidgetPalette.accent(provider, scheme),
                          size: 6.4, lineWidth: 0.95)
                          .widgetAccentable()
                      }
                      if marks.secondary {
                        WidgetBrandMark(
                          provider: provider,
                          color: provider == .codex ? WidgetPalette.cardAccent(scheme) : WidgetPalette.accent(.gemini, scheme),
                          size: 6.2, outlined: provider == .gemini, lineWidth: 0.95)
                          .widgetAccentable()
                      }
                    }
                    .offset(y: 9.0)
                  }
                  .frame(maxWidth: .infinity, maxHeight: .infinity)
                  .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
              }
            }
          }
          .frame(maxHeight: .infinity)
        }
      }

      WidgetPalette.divider(scheme).frame(height: 0.7)
        .padding(.top, 4)

      // Bottom summary: 2-row history when a date is selected, or hero + mini leaf
      if let selected {
        let det = entry.data.dayDetail(for: selected, provider: provider, showGeminiLimits: entry.showGeminiLimits)
        let title1 = provider == .codex ? "自动重置" : "福利重置"
        let title2 = provider == .codex ? "重置卡" : "额度调整"
        VStack(spacing: 0) {
          HStack(spacing: 6) {
            WidgetBrandMark(
              provider: provider, color: WidgetPalette.accent(provider, scheme), size: 7, lineWidth: 1.0)
              .widgetAccentable()
            Text("\(selected.month)月\(selected.day)日 · \(title1)")
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(WidgetPalette.secondary(scheme))
            Spacer()
            Text(det.primary)
              .font(.system(size: 13, weight: .semibold))
              .monospacedDigit()
              .foregroundStyle(WidgetPalette.primary(scheme))
          }
          .frame(height: 30)
          WidgetPalette.divider(scheme).frame(height: 0.55)
          HStack(spacing: 6) {
            WidgetBrandMark(
              provider: provider,
              color: provider == .codex ? WidgetPalette.cardAccent(scheme) : WidgetPalette.accent(.gemini, scheme),
              size: 7, outlined: provider == .gemini, lineWidth: 1.0)
              .widgetAccentable()
            Text(title2)
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(WidgetPalette.secondary(scheme))
            Spacer()
            Text(det.secondary)
              .font(.system(size: 13, weight: .semibold))
              .monospacedDigit()
              .foregroundStyle(WidgetPalette.primary(scheme))
          }
          .frame(height: 30)
        }
        .frame(height: 62)
      } else {
        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 3) {
            Text(entry.data.upcomingKicker(for: provider, compact: false))
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(
                entry.data.isCardOnlyHeadline(for: provider)
                  ? WidgetPalette.cardAccent(scheme)
                  : WidgetPalette.secondary(scheme))
            Text(entry.data.upcomingTitle(for: provider, compact: false))
              .font(.system(size: hasNext ? 21 : 17, weight: hasNext ? .bold : .semibold))
              .tracking(-0.2)
              .monospacedDigit()
              .lineLimit(1)
              .minimumScaleFactor(0.76)
              .foregroundStyle(WidgetPalette.primary(scheme))
          }
          Spacer()
          WidgetMiniLeaf(
            provider: provider,
            monthLabel: entry.data.leafMonth(for: provider),
            dayLabel: entry.data.leafDay(for: provider),
            isCard: entry.data.isCardOnlyHeadline(for: provider),
            width: 48,
            height: 44)
        }
        .frame(height: 62)
      }
    }
    .padding(14)
    .widgetGlassBackground()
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
    .description("1×1 小号：点左上角胶囊切换 Codex/Gemini，点日期看当天记录。")
    .supportedFamilies([.systemSmall])
    .contentMarginsDisabled()
    .containerBackgroundRemovable(true)
  }
}

struct QuotaDualMediumWidget: Widget {
  let kind = "QuotaDualMediumWidget"
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: DualWidgetConfigIntent.self, provider: DualMediumProvider()) { entry in
      DualMediumWidgetView(entry: entry)
    }
    .configurationDisplayName("AI 额度重置 · 双源并排")
    .description("横向 2×1 中号：左 Codex 右 Gemini，点任一侧切换近期记录。")
    .supportedFamilies([.systemMedium])
    .contentMarginsDisabled()
    .containerBackgroundRemovable(true)
  }
}

struct QuotaWeekMediumWidget: Widget {
  let kind = "QuotaWeekMediumWidget"
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: WeekWidgetConfigIntent.self, provider: WeekMediumProvider()) { entry in
      WeekMediumWidgetView(entry: entry)
    }
    .configurationDisplayName("AI 额度重置 · 单源周历")
    .description("横向 2×1 中号：点左上角切换来源，点日期看当天记录。")
    .supportedFamilies([.systemMedium])
    .contentMarginsDisabled()
    .containerBackgroundRemovable(true)
  }
}

struct QuotaLargeMonthWidget: Widget {
  let kind = "QuotaLargeMonthWidget"
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: LargeWidgetConfigIntent.self, provider: LargeMonthProvider()) { entry in
      LargeMonthWidgetView(entry: entry)
    }
    .configurationDisplayName("AI 额度重置 · 完整月历")
    .description("2×2 大号完整月历：支持切换 Codex/Gemini、翻月与点选日期查看记录。")
    .supportedFamilies([.systemLarge])
    .contentMarginsDisabled()
    .containerBackgroundRemovable(true)
  }
}

@main
struct QuotaWatchWidgetBundle: WidgetBundle {
  var body: some Widget {
    QuotaSmallWeekWidget()
    QuotaDualMediumWidget()
    QuotaWeekMediumWidget()
    QuotaLargeMonthWidget()
  }
}
