import AppIntents
import Foundation
import WidgetKit

enum WidgetProviderOption: String, AppEnum {
  case codex
  case gemini

  static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "额度来源")
  static let caseDisplayRepresentations: [WidgetProviderOption: DisplayRepresentation] = [
    .codex: "Codex (OpenAI)",
    .gemini: "Gemini (Antigravity)",
  ]

  var provider: Provider { self == .codex ? .codex : .gemini }
}

struct SmallWidgetConfigIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "AI 额度小号设置"
  static let description = IntentDescription("选择小号小组件显示的来源与选项。")

  @Parameter(title: "来源", default: .codex)
  var provider: WidgetProviderOption

  @Parameter(title: "显示 Gemini 提额公告", default: false)
  var showGeminiLimits: Bool
}

struct DualWidgetConfigIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "双源中号设置"
  static let description = IntentDescription("设置是否同时标记 Gemini 提额调整公告。")

  @Parameter(title: "显示 Gemini 提额公告", default: false)
  var showGeminiLimits: Bool
}

struct WeekWidgetConfigIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "周历中号设置"
  static let description = IntentDescription("设置是否同时标记 Gemini 提额调整公告。")

  @Parameter(title: "显示 Gemini 提额公告", default: false)
  var showGeminiLimits: Bool
}

struct LargeWidgetConfigIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "月历大号设置"
  static let description = IntentDescription("设置是否同时标记 Gemini 提额调整公告。")

  @Parameter(title: "显示 Gemini 提额公告", default: false)
  var showGeminiLimits: Bool
}

struct SwitchSmallProviderIntent: AppIntent {
  static let title: LocalizedStringResource = "切换小号来源"
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult {
    WidgetStore.toggleSmallProvider()
    WidgetCenter.shared.reloadTimelines(ofKind: "QuotaSmallWeekWidget")
    return .result()
  }
}

struct SwitchWeekProviderIntent: AppIntent {
  static let title: LocalizedStringResource = "切换周历来源"
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult {
    WidgetStore.toggleWeekProvider()
    WidgetCenter.shared.reloadTimelines(ofKind: "QuotaWeekMediumWidget")
    return .result()
  }
}

struct SwitchLargeProviderIntent: AppIntent {
  static let title: LocalizedStringResource = "切换月历来源"
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult {
    WidgetStore.toggleLargeProvider()
    WidgetCenter.shared.reloadTimelines(ofKind: "QuotaLargeMonthWidget")
    return .result()
  }
}

struct ShiftLargeMonthIntent: AppIntent {
  static let title: LocalizedStringResource = "切换月份"
  static let openAppWhenRun = false

  @Parameter(title: "偏移月份")
  var delta: Int

  init() {}
  init(delta: Int) { self.delta = delta }

  func perform() async throws -> some IntentResult {
    WidgetStore.shiftLargeMonth(by: delta)
    WidgetCenter.shared.reloadTimelines(ofKind: "QuotaLargeMonthWidget")
    return .result()
  }
}

struct JumpLargeTodayIntent: AppIntent {
  static let title: LocalizedStringResource = "回到本月今天"
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult {
    WidgetStore.jumpLargeToday()
    WidgetCenter.shared.reloadTimelines(ofKind: "QuotaLargeMonthWidget")
    return .result()
  }
}

struct SelectWidgetDayIntent: AppIntent {
  static let title: LocalizedStringResource = "查看日期记录"
  static let openAppWhenRun = false

  @Parameter(title: "日期键")
  var dayKey: Int

  @Parameter(title: "目标")
  var target: String

  init() {}
  init(dayKey: Int, target: String) {
    self.dayKey = dayKey
    self.target = target
  }

  func perform() async throws -> some IntentResult {
    WidgetStore.selectDay(dayKey, target: target, todayKey: Day(Date()).key)
    let kind: String = {
      switch target {
      case "small": return "QuotaSmallWeekWidget"
      case "large": return "QuotaLargeMonthWidget"
      default: return "QuotaWeekMediumWidget"
      }
    }()
    WidgetCenter.shared.reloadTimelines(ofKind: kind)
    return .result()
  }
}

struct ToggleDualDetailIntent: AppIntent {
  static let title: LocalizedStringResource = "切换近期记录"
  static let openAppWhenRun = false

  @Parameter(title: "来源")
  var side: String

  init() {}
  init(side: String) { self.side = side }

  func perform() async throws -> some IntentResult {
    WidgetStore.toggleDualDetail(side: side)
    WidgetCenter.shared.reloadTimelines(ofKind: "QuotaDualMediumWidget")
    return .result()
  }
}

struct RefreshWidgetsIntent: AppIntent {
  static let title: LocalizedStringResource = "刷新重置公告"
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult {
    _ = await WidgetStore.fetchLatest(force: true, now: Date())
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}
