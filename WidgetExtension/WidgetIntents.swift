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

struct SwitchWeekProviderIntent: AppIntent {
  static let title: LocalizedStringResource = "切换额度来源"
  static let description = IntentDescription("在 Codex 与 Gemini 之间切换。")

  func perform() async throws -> some IntentResult {
    _ = WidgetStore.toggleWeekProvider()
    WidgetCenter.shared.reloadTimelines(ofKind: "QuotaWeekMediumWidget")
    return .result()
  }
}
