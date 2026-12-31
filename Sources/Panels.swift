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
              Text("下次重置 · 北京时间")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Accent.subtle(appearance))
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
          Text("下次重置 · 北京时间")
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Accent.subtle(appearance))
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
    let entry = gemini.days[day]
    let limit = ui.showGeminiLimits ? entry?.limit : nil
    let rows: [(Bool, GeminiNotice?)] = [(false, entry?.reset), (true, limit)]
    return VStack(spacing: 0) {
      ForEach(0..<rows.count, id: \.self) { idx in
        let isLimit = rows[idx].0
        let value = rows[idx].1?.historyValue(now: gemini.now) ?? "—"
        if idx == 1 { rule }
        HStack(spacing: 7) {
          Marker(provider: .gemini, secondary: isLimit, size: 6.2).frame(width: 10)
          Text(isLimit ? "额度调整" : "福利重置")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Accent.subtle(appearance))
            .fixedSize(horizontal: true, vertical: false)
          Spacer(minLength: 4)
          timing(value, size: 12.5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text((isLimit ? "额度调整 " : "福利重置 ") + value))
        .frame(height: 36)
      }
    }.frame(maxHeight: .infinity)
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
          Text(line.title)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Accent.subtle(appearance))
            .fixedSize(horizontal: true, vertical: false)
          Spacer(minLength: 4)
          timing(line.value, size: 12.5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(line.title + " " + line.value))
        .frame(height: 36)
      }
    }.frame(maxHeight: .infinity)
  }

  var settings: some View {
    VStack(spacing: 0) {
      let rows = ScreenState.menu
      ForEach(rows.indices, id: \.self) { index in
        let action = rows[index].0
        let label = rows[index].1
        let toggle = (action == .lock || action == .startup || action == .contrast || action == .geminiLimits || action == .desktopWindow)
        HStack(spacing: 0) {
          Button {
            model.send(action)
          } label: {
            HStack(spacing: 8) {
              Group {
                if action == .geminiLimits {
                  BrandMark(provider: .gemini, color: Accent.gemini, size: 12.5, outlined: true)
                } else {
                  Image(systemName: settingsIcon(action))
                    .font(.system(size: 12.5, weight: .medium))
                }
              }
              .frame(width: 18).accessibilityHidden(true)
              Text(label).font(.system(size: compact ? 12 : 13, weight: .regular))
              Spacer(minLength: 4)
              if action == .refresh {
                Text(refreshStatus)
                  .font(.system(size: 11.5, weight: .medium))
                  .monospacedDigit()
                  .foregroundStyle(Accent.subtle(appearance))
                  .minimumScaleFactor(0.8)
              } else if !toggle {
                Image(systemName: "chevron.right")
                  .font(.system(size: 10, weight: .semibold))
                  .foregroundStyle(Accent.subtle(appearance))
                  .accessibilityHidden(true)
              }
            }
            .padding(.leading, 4).padding(.trailing, 4)
            .frame(height: compact ? 18 : 27)
            .foregroundStyle(action == .go(.exit) ? warning : textColor)
            .controlFace(radius: 8)
          }
          .accessibilityLabel(Text(action == .refresh ? label + "，" + refreshStatus : label))
          .accessibilityHidden(toggle)
          if toggle {
            let current: Bool = {
              switch action {
              case .desktopWindow: return ui.showDesktopWindow
              case .lock: return ui.locked
              case .contrast: return ui.deeper
              case .geminiLimits: return ui.showGeminiLimits
              default: return ui.startup
              }
            }()
            Toggle(label, isOn: Binding(get: { current }, set: { _ in model.send(action) }))
              .labelsHidden().controlSize(compact ? .mini : .small)
              .shadow(color: .clear, radius: 0)
              .accessibilityLabel(Text(label))
              .padding(.leading, 4)
          }
        }.frame(width: 245, height: compact ? 18 : 27)
      }
      Spacer(minLength: 2)
      rule.frame(width: 245)
      HStack(spacing: 6) {
        Marker(provider: .codex, secondary: false, size: 7.5)
        Text("自动")
        Marker(provider: .codex, secondary: true, size: 7.5).padding(.leading, 3)
        Text("重置卡")
        Marker(provider: .gemini, secondary: false, size: 7.5).padding(.leading, 3)
        Text("Gemini")
        Spacer()
        Text("15分钟").font(.system(size: 11, weight: .medium)).monospacedDigit()
      }.frame(width: 245, height: compact ? 22 : 32)
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Accent.subtle(appearance))
      if !compact {
        Text("北京时间 · 仅读取公开公告")
          .font(.system(size: 11.5, weight: .regular))
          .foregroundStyle(Accent.subtle(appearance))
          .padding(.bottom, 10)
          .opacity(Double(max(0, (model.expansion - 0.45) / 0.55)))
      }
    }.frame(height: max(1, model.currentHeight - 42))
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
    case .desktopWindow: return "macwindow"
    case .contrast: return "circle.lefthalf.filled"
    case .lock: return ui.locked ? "lock.fill" : "lock.open"
    case .startup: return "power"
    case .restore: return "arrow.up.right.square"
    case .refresh: return "arrow.clockwise"
    default: return "power.circle"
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

struct SummaryLine {
  let title, value: String
  init(auto: Bool, day: Day?, data: Snapshot) {
    if let day {
      title = auto ? "自动重置" : "重置卡"
      let entry = data.days[day]
      value = (auto ? entry?.auto : entry?.card)?.history(data.now) ?? "—"
    } else if !auto, let card = data.card {
      let done = card.stage(data.now) == .done
      title = done ? "重置卡" : "重置卡 · 手动"
      value = done ? "已发卡 · 需手动使用" : card.timing(data.now)
    } else {
      title = "自动重置"
      value = data.headline
    }
  }
}
