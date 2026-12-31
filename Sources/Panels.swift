import SwiftUI

extension CalendarRoot {
  var rule: some View {
    (appearance == .dark ? Color.white : Color.primary).opacity(0.22).frame(height: 0.75)
      .shadow(color: .clear, radius: 0)
      .accessibilityHidden(true)
  }
  var footer: some View {
    VStack(spacing: 0) {
      rule
      if case .history(let d) = ui.page {
        if ui.provider == .gemini {
          geminiSummaries(day: d)
        } else {
          summaries(day: d)
        }
      } else if ui.provider == .gemini {
        geminiHero
      } else if data.card != nil {
        summaries(day: nil)
      } else {
        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 3) {
            if data.reset != nil {
              HStack(spacing: 4) {
                Text("下次重置 · 北京时间")
                  .font(.system(size: 11.5, weight: .medium))
                  .foregroundStyle(Accent.subtle(appearance))
                if let cond = data.reset?.conditionLabel {
                  Text(cond)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Accent.subtle(appearance).opacity(0.9))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
              }
            }
            timing(data.headline, size: data.reset == nil ? 16 : 21.5, large: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          Canvas { context, _ in
            context.withCGContext { cg in LeafPainter(cg: cg).leaf(data.reset, 5) }
          }
          .frame(width: 54, height: 60)
          .shadow(color: .clear, radius: 0)
          .accessibilityHidden(true)
        }.frame(maxHeight: .infinity)
      }
    }
  }
  var geminiHero: some View {
    let next = gemini.upcomingReset
    let nextLabel: String = {
      guard let next else { return noReset }
      let d = Day(next.published)
      let t = Beijing.time(next.published)
      if d == gemini.today { return "今天 \(t)" }
      if d == gemini.today.adding(1) { return "明天 \(t)" }
      return "\(d.month)月\(d.day)日 \(t)"
    }()
    return HStack(spacing: 8) {
      VStack(alignment: .leading, spacing: 3) {
        if next != nil {
          HStack(spacing: 4) {
            Text("下次重置 · 北京时间")
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(Accent.subtle(appearance))
            if let cond = next?.conditionLabel {
              Text(cond)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Accent.subtle(appearance).opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
          }
        }
        Text(nextLabel)
          .font(
            .system(
              size: next == nil ? 16 : 21.5,
              weight: next == nil ? .medium : .semibold)
          )
          .tracking(next == nil ? -0.1 : -0.3)
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.72)
          .allowsTightening(true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Canvas { context, _ in
        context.withCGContext { cg in LeafPainter(cg: cg).geminiLeaf(next, 5) }
      }
      .frame(width: 54, height: 60)
      .shadow(color: .clear, radius: 0)
      .accessibilityHidden(true)
    }.frame(maxHeight: .infinity)
  }
  private func geminiSummaries(day: Day) -> some View {
    let entry = gemini.days[day]?.reset
    let value = entry?.historyValue(now: gemini.now) ?? "—"
    let cond = entry?.conditionLabel
    return HStack(spacing: 8) {
      Marker(provider: .gemini, secondary: false, size: 7.0).frame(width: 12)
      HStack(spacing: 3) {
        Text("自动重置")
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(Accent.subtle(appearance))
          .fixedSize(horizontal: true, vertical: false)
        if let cond {
          Text(cond)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(Accent.subtle(appearance).opacity(0.88))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
      }
      Spacer(minLength: 4)
      timing(value, size: 14)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(Text("自动重置" + (cond ?? "") + " " + value))
    .frame(maxHeight: .infinity)
  }
  func timing(_ value: String, size: CGFloat, large: Bool = false) -> some View {
    let multi = value.contains(" 至 ")
    let text = value.replacingOccurrences(of: " 至 ", with: "\n至 ")
    return Text(text)
      .font(
        .system(
          size: multi ? (large ? 14.5 : 11.5) : size,
          weight: large ? (data.reset != nil ? .semibold : .medium) : .medium)
      )
      .tracking(large ? (data.reset != nil ? -0.3 : -0.1) : 0)
      .monospacedDigit()
      .lineLimit(multi ? 2 : 1)
      .multilineTextAlignment(large ? .leading : .trailing)
      .minimumScaleFactor(0.72)
      .allowsTightening(true)
      .accessibilityLabel(Text(value))
  }
  private func summaries(day: Day?) -> some View {
    VStack(spacing: 0) {
      ForEach([true, false], id: \.self) { auto in
        let line = SummaryLine(auto: auto, day: day, data: data)
        if !auto { rule }
        HStack(spacing: 7) {
          Marker(auto: auto, size: 6).frame(width: 10)
          HStack(spacing: 3) {
            Text(line.title)
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(Accent.subtle(appearance))
              .fixedSize(horizontal: true, vertical: false)
            if let cond = line.condition {
              Text(cond)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Accent.subtle(appearance).opacity(0.88))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
          }
          Spacer(minLength: 4)
          timing(line.value, size: 12.5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(line.title + (line.condition ?? "") + " " + line.value))
        .frame(height: 36)
      }
    }.frame(maxHeight: .infinity)
  }

  private var cardFill: Color {
    appearance == .dark ? Color.white.opacity(0.075) : Color.black.opacity(0.045)
  }
  private var cardStroke: Color {
    (appearance == .dark ? Color.white : Color.primary).opacity(appearance == .dark ? 0.14 : 0.10)
  }
  private var rowDivider: some View {
    (appearance == .dark ? Color.white : Color.primary)
      .opacity(appearance == .dark ? 0.11 : 0.08)
      .frame(height: 0.5)
      .padding(.leading, compact ? 33 : 42)
      .shadow(color: .clear, radius: 0)
      .accessibilityHidden(true)
  }
  @ViewBuilder private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    let radius: CGFloat = compact ? 11 : 14
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    VStack(spacing: 0) { content() }
      .frame(width: 245)
      .background(shape.fill(cardFill))
      .clipShape(shape)
      .overlay(shape.strokeBorder(cardStroke, lineWidth: 0.6).allowsHitTesting(false))
      .shadow(color: .clear, radius: 0)
  }
  private func settingsBadge(_ action: Action) -> some View {
    let dark = appearance == .dark
    let (bg, fg): (Color, Color) = {
      switch action {
      case .contrast:
        return (
          (dark ? Accent.pearl : Accent.blue).opacity(dark ? 0.14 : 0.11),
          dark ? Accent.pearl : Accent.blue
        )
      case .lock:
        if ui.locked {
          return (
            (dark ? Accent.sun : Accent.gold).opacity(0.18),
            dark ? Accent.sun : Accent.gold
          )
        }
        return (
          (dark ? Accent.pearl : Accent.blue).opacity(dark ? 0.14 : 0.11),
          dark ? Accent.pearl : Accent.blue
        )
      case .startup, .refresh:
        return (
          (dark ? Accent.sky : Accent.blue).opacity(dark ? 0.22 : 0.12),
          dark ? Color(red: 0.76, green: 0.91, blue: 1.0) : Accent.blue
        )
      case .restore:
        return (
          (dark ? Accent.pearl : Accent.blue).opacity(dark ? 0.14 : 0.11),
          dark ? Accent.pearl : Accent.blue
        )
      default:
        return (
          (dark ? Accent.coral : Accent.destructive).opacity(0.18),
          dark ? Color(red: 1.0, green: 0.74, blue: 0.70) : Accent.destructive
        )
      }
    }()
    let box: CGFloat = compact ? 16 : 22
    let r: CGFloat = compact ? 4.5 : 6.5
    return ZStack {
      RoundedRectangle(cornerRadius: r, style: .continuous)
        .fill(bg)
        .overlay(
          RoundedRectangle(cornerRadius: r, style: .continuous)
            .strokeBorder(fg.opacity(dark ? 0.20 : 0.16), lineWidth: 0.5)
        )
      Image(systemName: settingsIcon(action))
        .font(.system(size: compact ? 9.2 : 11.5, weight: .semibold))
        .foregroundStyle(fg)
    }
    .frame(width: box, height: box)
    .shadow(color: .clear, radius: 0)
    .accessibilityHidden(true)
  }
  private func settingsRow(_ action: Action, _ label: String) -> some View {
    let toggle = (action == .lock || action == .startup || action == .contrast)
    let isExit = action == .go(.exit)
    let rowH: CGFloat = compact ? 21.5 : 31.5
    return Button {
      model.send(action)
    } label: {
      HStack(spacing: compact ? 7 : 10) {
        settingsBadge(action)
        Text(label)
          .font(.system(size: compact ? 11.5 : 12.8, weight: isExit ? .medium : .regular))
          .foregroundStyle(isExit ? warning : textColor)
        Spacer(minLength: 4)
        if toggle {
          let current: Bool = {
            switch action {
            case .lock: return ui.locked
            case .contrast: return ui.deeper
            default: return ui.startup
            }
          }()
          Toggle(label, isOn: Binding(get: { current }, set: { _ in model.send(action) }))
            .labelsHidden()
            .controlSize(compact ? .mini : .small)
            .shadow(color: .clear, radius: 0)
            .accessibilityLabel(Text(label))
        } else if action == .refresh {
          Text(refreshStatus)
            .font(.system(size: compact ? 10 : 11, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(Accent.subtle(appearance))
            .minimumScaleFactor(0.8)
            .padding(.horizontal, compact ? 5 : 7)
            .padding(.vertical, compact ? 1 : 2.5)
            .background(
              Capsule().fill(
                (appearance == .dark ? Color.white : Color.primary)
                  .opacity(appearance == .dark ? 0.08 : 0.06))
            )
            .shadow(color: .clear, radius: 0)
        } else {
          Image(systemName: "chevron.right")
            .font(.system(size: compact ? 9 : 10, weight: .semibold))
            .foregroundStyle((isExit ? warning : Accent.subtle(appearance)).opacity(0.75))
            .accessibilityHidden(true)
        }
      }
      .padding(.horizontal, compact ? 10 : 10)
      .frame(width: 245, height: rowH)
      .contentShape(Rectangle())
    }
    .buttonStyle(SettingsRowButtonStyle(dark: appearance == .dark))
    .accessibilityLabel(Text(action == .refresh ? label + "，" + refreshStatus : label))
  }
  var settings: some View {
    let toggleGroup: [(Action, String)] = [
      (.contrast, "加深背景"), (.lock, "锁定位置"), (.startup, "登录时自动启动"),
    ]
    let actionGroup: [(Action, String)] = [
      (.restore, "移回主屏右上角"), (.refresh, "立即刷新"),
    ]
    let exitRow: (Action, String) = (.go(.exit), "退出日历")
    return VStack(spacing: 0) {
      if compact {
        settingsCard {
          ForEach(toggleGroup.indices, id: \.self) { i in
            if i > 0 { rowDivider }
            settingsRow(toggleGroup[i].0, toggleGroup[i].1)
          }
        }
        Spacer().frame(height: 6)
        settingsCard {
          ForEach(actionGroup.indices, id: \.self) { i in
            if i > 0 { rowDivider }
            settingsRow(actionGroup[i].0, actionGroup[i].1)
          }
          rowDivider
          settingsRow(exitRow.0, exitRow.1)
        }
        Spacer(minLength: 3)
        settingsLegend
          .frame(width: 245, height: 18)
          .padding(.bottom, 5)
      } else {
        Spacer().frame(height: 2)
        settingsCard {
          ForEach(toggleGroup.indices, id: \.self) { i in
            if i > 0 { rowDivider }
            settingsRow(toggleGroup[i].0, toggleGroup[i].1)
          }
        }
        Spacer().frame(height: 9)
        settingsCard {
          ForEach(actionGroup.indices, id: \.self) { i in
            if i > 0 { rowDivider }
            settingsRow(actionGroup[i].0, actionGroup[i].1)
          }
        }
        Spacer().frame(height: 9)
        settingsCard {
          settingsRow(exitRow.0, exitRow.1)
        }
        Spacer(minLength: 8)
        settingsLegend
          .padding(.horizontal, 9)
          .frame(width: 245, height: 25)
          .background(Capsule().fill(cardFill))
          .overlay(Capsule().strokeBorder(cardStroke, lineWidth: 0.5).allowsHitTesting(false))
          .shadow(color: .clear, radius: 0)
        Text("北京时间 · 仅读取公开公告")
          .font(.system(size: 10.5, weight: .regular))
          .foregroundStyle(Accent.subtle(appearance).opacity(0.78))
          .padding(.top, 7)
          .padding(.bottom, 13)
          .opacity(Double(max(0, (model.expansion - 0.45) / 0.55)))
      }
    }.frame(height: max(1, model.currentHeight - 42), alignment: .top)
  }
  private var settingsLegend: some View {
    HStack(spacing: compact ? 4.5 : 4) {
      Marker(provider: .codex, secondary: false, size: compact ? 6.2 : 6.4)
      Text("自动")
      Marker(provider: .codex, secondary: true, size: compact ? 6.2 : 6.4).padding(.leading, 1)
      Text("发重置卡")
      Marker(provider: .gemini, secondary: false, size: compact ? 6.2 : 6.4).padding(.leading, 1)
      Text("Antigravity")
      Spacer(minLength: 2)
      Text("15分钟")
        .font(.system(size: compact ? 9.5 : 9.5, weight: .medium))
        .monospacedDigit()
    }
    .font(.system(size: compact ? 9.8 : 9.8, weight: .medium))
    .lineLimit(1)
    .fixedSize(horizontal: false, vertical: true)
    .foregroundStyle(Accent.subtle(appearance))
  }
  var refreshStatus: String {
    if ui.busy { return "更新中" }
    if ui.provider == .gemini {
      if gemini.failed { return "上次更新失败" }
    } else {
      if data.failed { return "上次更新失败" }
      if data.delayed { return "来源可能延迟" }
    }
    return "下次 \(Beijing.time(Beijing.next(data.now)))"
  }
  func settingsIcon(_ action: Action) -> String {
    switch action {
    case .contrast: return "circle.lefthalf.filled"
    case .lock: return ui.locked ? "lock.fill" : "lock.open"
    case .startup: return "power"
    case .restore: return "arrow.up.right.square"
    case .refresh: return "arrow.clockwise"
    default: return "rectangle.portrait.and.arrow.right"
    }
  }
  var confirmExit: some View {
    VStack(spacing: 0) {
      Spacer()
      Image(systemName: "power.circle.fill")
        .font(.system(size: 32, weight: .medium))
        .foregroundStyle(warning)
        .shadow(color: .clear, radius: 0)
        .accessibilityHidden(true)
      Text("确定退出日历？")
        .font(.system(size: 15.5, weight: .semibold))
        .padding(.top, 9)
      Text("退出后会暂停提醒")
        .font(.system(size: 12.5, weight: .regular))
        .foregroundStyle(Accent.subtle(appearance))
        .padding(.top, 4)
      Spacer()
      HStack(spacing: 11) {
        Button {
          model.send(.go(.main))
        } label: {
          Text("取消")
            .font(.system(size: 13, weight: .medium))
            .frame(width: 117, height: 34)
            .controlFace(filled: true, radius: 17)
        }
        Button(role: .destructive) {
          model.send(.quit)
        } label: {
          Text("退出")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Accent.ink)
            .shadow(color: .clear, radius: 0)
            .frame(width: 117, height: 34)
            .background(Accent.coral, in: Capsule())
        }
      }.padding(.bottom, 16)
    }.frame(height: max(1, model.currentHeight - 42))
  }
}

private struct SettingsRowButtonStyle: ButtonStyle {
  let dark: Bool
  @Environment(\.accessibilityReduceMotion) var still
  func makeBody(configuration: Configuration) -> some View {
    SettingsRowHoverBody(configuration: configuration, dark: dark, still: still)
  }
}
private struct SettingsRowHoverBody: View {
  let configuration: ButtonStyle.Configuration
  let dark: Bool
  let still: Bool
  @Environment(\.isEnabled) var enabled
  private typealias HoverState = SwiftUI.State<Bool>
  @HoverState private var hover: Bool = false
  var body: some View {
    configuration.label
      .background(
        (dark ? Color.white : Color.primary).opacity(
          configuration.isPressed ? (dark ? 0.14 : 0.10) : hover ? (dark ? 0.08 : 0.055) : 0
        )
      )
      .overlay(PointingHandCursor(active: enabled))
      .onHover { hover = $0 }
      .animation(still ? nil : .easeOut(duration: 0.12), value: hover)
  }
}

struct SummaryLine {
  let title, value: String
  let condition: String?
  init(auto: Bool, day: Day?, data: Snapshot) {
    if let day {
      title = auto ? "自动重置" : "发重置卡"
      let entry = data.days[day]
      let target = auto ? entry?.auto : entry?.card
      value = target?.history(data.now) ?? "—"
      condition = target?.conditionLabel
    } else if !auto, let card = data.card {
      let done = card.stage(data.now) == .done
      title = done ? "发重置卡" : "发重置卡 · 手动"
      value = done ? "已发卡 · 需手动使用" : card.timing(data.now)
      condition = card.conditionLabel
    } else {
      title = "自动重置"
      value = data.headline
      condition = data.reset?.conditionLabel
    }
  }
}
