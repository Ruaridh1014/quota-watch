import SwiftUI

extension CalendarRoot {
  var rule: some View {
    (appearance == .dark ? Color.white : Color.primary).opacity(0.28).frame(height: 0.75)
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
                    .foregroundStyle(Accent.subtle(appearance))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
              }
            }
            timing(data.headline, size: data.reset == nil ? 16 : 21.5, large: true)
          }
          .shadow(color: Accent.legibilityShadow(appearance), radius: 1.5, x: 0, y: 0.7)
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
                .foregroundStyle(Accent.subtle(appearance))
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
      .shadow(color: Accent.legibilityShadow(appearance), radius: 1.5, x: 0, y: 0.7)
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
            .foregroundStyle(Accent.subtle(appearance))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
      }
      .shadow(color: Accent.legibilityShadow(appearance), radius: 1.3, x: 0, y: 0.6)
      Spacer(minLength: 4)
      timing(value, size: 14)
        .shadow(color: Accent.legibilityShadow(appearance), radius: 1.3, x: 0, y: 0.6)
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
                .foregroundStyle(Accent.subtle(appearance))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
          }
          .shadow(color: Accent.legibilityShadow(appearance), radius: 1.3, x: 0, y: 0.6)
          Spacer(minLength: 4)
          timing(line.value, size: 12.5)
            .shadow(color: Accent.legibilityShadow(appearance), radius: 1.3, x: 0, y: 0.6)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(line.title + (line.condition ?? "") + " " + line.value))
        .frame(height: 36)
      }
    }.frame(maxHeight: .infinity)
  }

  private var cardFill: Color {
    appearance == .dark ? Color.black.opacity(0.24) : Color.black.opacity(0.055)
  }
  private var cardStroke: Color {
    (appearance == .dark ? Color.white : Color.primary).opacity(appearance == .dark ? 0.24 : 0.12)
  }
  private func toggleTint(for action: Action, active: Bool) -> (
    glassTint: Color?, fill: Color, stroke: Color, iconBg: Color, iconFg: Color, statusDot: Color, statusFg: Color
  ) {
    let dark = appearance == .dark
    if !active {
      return (
        glassTint: dark ? Color.black.opacity(0.26) : Color.white.opacity(0.10),
        fill: cardFill,
        stroke: cardStroke,
        iconBg: (dark ? Color.white : Color.primary).opacity(dark ? 0.14 : 0.08),
        iconFg: (dark ? Color.white : Color.primary).opacity(dark ? 0.90 : 0.78),
        statusDot: (dark ? Color.white : Color.primary).opacity(dark ? 0.56 : 0.34),
        statusFg: Accent.subtle(appearance)
      )
    }
    switch action {
    case .lock:
      let accent = dark ? Accent.sun : Accent.gold
      return (
        glassTint: accent.opacity(dark ? 0.28 : 0.20),
        fill: accent.opacity(dark ? 0.24 : 0.15),
        stroke: accent.opacity(dark ? 0.54 : 0.38),
        iconBg: accent.opacity(dark ? 0.30 : 0.22),
        iconFg: dark ? Color(red: 1.0, green: 0.92, blue: 0.66) : Accent.gold,
        statusDot: dark ? Accent.sun : Accent.gold,
        statusFg: dark ? Color(red: 1.0, green: 0.91, blue: 0.64) : Accent.gold
      )
    case .contrast:
      let accent = dark ? Accent.pearl : Accent.blue
      return (
        glassTint: accent.opacity(dark ? 0.24 : 0.18),
        fill: accent.opacity(dark ? 0.20 : 0.14),
        stroke: accent.opacity(dark ? 0.48 : 0.34),
        iconBg: accent.opacity(dark ? 0.26 : 0.18),
        iconFg: dark ? .white : Accent.blue,
        statusDot: dark ? .white : Accent.blue,
        statusFg: dark ? .white : Accent.blue
      )
    default:
      let accent = dark ? Accent.sky : Accent.blue
      return (
        glassTint: accent.opacity(dark ? 0.28 : 0.20),
        fill: accent.opacity(dark ? 0.24 : 0.15),
        stroke: accent.opacity(dark ? 0.54 : 0.36),
        iconBg: accent.opacity(dark ? 0.30 : 0.20),
        iconFg: dark ? Color(red: 0.82, green: 0.94, blue: 1.0) : Accent.blue,
        statusDot: dark ? Accent.sky : Accent.blue,
        statusFg: dark ? Color(red: 0.80, green: 0.93, blue: 1.0) : Accent.blue
      )
    }
  }
  private func isToggleOn(_ action: Action) -> Bool {
    switch action {
    case .lock: return ui.locked
    case .contrast: return ui.deeper
    default: return ui.startup
    }
  }
  private func bentoToggleTile(_ action: Action, _ title: String, _ accessibilityName: String) -> some View {
    let active = isToggleOn(action)
    let tone = toggleTint(for: action, active: active)
    let radius: CGFloat = compact ? 15 : 18
    let iconSize: CGFloat = compact ? 25 : 32
    let tileH: CGFloat = compact ? 68 : 88
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    return Button {
      model.send(action)
    } label: {
      VStack(spacing: compact ? 4 : 7) {
        ZStack {
          Circle()
            .fill(tone.iconBg)
            .overlay(Circle().strokeBorder(tone.iconFg.opacity(active ? 0.30 : 0.12), lineWidth: 0.5))
          Image(systemName: settingsIcon(action))
            .font(.system(size: compact ? 11.5 : 14, weight: .semibold))
            .foregroundStyle(tone.iconFg)
        }
        .frame(width: iconSize, height: iconSize)
        .shadow(color: .clear, radius: 0)
        VStack(spacing: compact ? 1 : 2) {
          Text(title)
            .font(.system(size: compact ? 11.5 : 12.5, weight: .medium))
            .foregroundStyle(active && appearance == .dark ? .white : textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.84)
          HStack(spacing: 3) {
            Circle()
              .fill(tone.statusDot)
              .frame(width: 4, height: 4)
            Text(active ? "开启" : "关闭")
              .font(.system(size: compact ? 9.2 : 9.8, weight: active ? .semibold : .medium))
              .foregroundStyle(tone.statusFg)
          }
        }
        .shadow(color: Accent.legibilityShadow(appearance), radius: 1.0, y: 0.5)
      }
      .frame(maxWidth: .infinity)
      .frame(height: tileH)
      .nativeGlass(
        in: shape,
        tint: tone.glassTint,
        interactive: true,
        fallbackFill: tone.fill,
        fallbackStroke: tone.stroke,
        fallbackLineWidth: active ? 0.85 : 0.65)
      .shadow(color: .clear, radius: 0)
      .contentShape(shape)
    }
    .buttonStyle(BentoTileButtonStyle(radius: radius, dark: appearance == .dark))
    .accessibilityLabel(Text(accessibilityName + (active ? "，已开启" : "，已关闭")))
    .accessibilityAddTraits(active ? .isSelected : [])
  }
  private func bentoActionTile(_ action: Action, _ title: String, _ subtitle: String?) -> some View {
    let dark = appearance == .dark
    let narrow = compact && contentW < 275
    let radius: CGFloat = compact ? 14 : 16
    let tileH: CGFloat = compact ? 46 : 60
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    let iconBg = (dark ? Accent.sky : Accent.blue).opacity(dark ? 0.22 : 0.12)
    let iconFg = dark ? Color(red: 0.82, green: 0.94, blue: 1.0) : Accent.blue
    return Button {
      model.send(action)
    } label: {
      HStack(spacing: narrow ? 5 : (compact ? 7 : 10)) {
        ZStack {
          Circle()
            .fill(iconBg)
            .overlay(Circle().strokeBorder(iconFg.opacity(0.24), lineWidth: 0.5))
          Image(systemName: settingsIcon(action))
            .font(.system(size: narrow ? 10 : (compact ? 11.2 : 13.5), weight: .semibold))
            .foregroundStyle(iconFg)
        }
        .frame(width: narrow ? 20 : (compact ? 23 : 30), height: narrow ? 20 : (compact ? 23 : 30))
        .shadow(color: .clear, radius: 0)
        VStack(alignment: .leading, spacing: compact ? 0.5 : 2) {
          Text(title)
            .font(.system(size: narrow ? 10.6 : (compact ? 11.4 : 12.5), weight: .medium))
            .foregroundStyle(textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
          if let subtitle {
            Text(subtitle)
              .font(.system(size: narrow ? 8.6 : (compact ? 9.1 : 10), weight: .regular))
              .monospacedDigit()
              .foregroundStyle(Accent.subtle(appearance))
              .lineLimit(1)
              .minimumScaleFactor(0.75)
          }
        }
        .shadow(color: Accent.legibilityShadow(appearance), radius: 1.0, y: 0.5)
        Spacer(minLength: 0)
      }
      .padding(.horizontal, narrow ? 6 : (compact ? 9 : 12))
      .frame(maxWidth: .infinity)
      .frame(height: tileH)
      .nativeGlass(
        in: shape,
        tint: dark ? Color.black.opacity(0.26) : Color.white.opacity(0.10),
        interactive: true,
        fallbackFill: cardFill,
        fallbackStroke: cardStroke,
        fallbackLineWidth: 0.65)
      .shadow(color: .clear, radius: 0)
      .contentShape(shape)
    }
    .buttonStyle(BentoTileButtonStyle(radius: radius, dark: dark))
    .accessibilityLabel(Text(subtitle.map { title + "，" + $0 } ?? title))
  }
  private func bentoExitControl(compactMode: Bool) -> some View {
    let dark = appearance == .dark
    let narrow = compactMode && contentW < 275
    let tint = (dark ? Color(red: 0.72, green: 0.22, blue: 0.20) : Accent.destructive).opacity(dark ? 0.34 : 0.18)
    let fill = (dark ? Color(red: 0.62, green: 0.18, blue: 0.16) : Accent.destructive).opacity(dark ? 0.30 : 0.12)
    let stroke = (dark ? Accent.coral : Accent.destructive).opacity(dark ? 0.48 : 0.28)
    let fg = dark ? Color(red: 1.0, green: 0.84, blue: 0.80) : Accent.destructive
    return Button {
      model.send(.go(.exit))
    } label: {
      Group {
        if compactMode {
          // Compact coral-tinted Liquid Glass exit tile with icon + label aligned to the 46pt row.
          HStack(spacing: narrow ? 2.5 : 4) {
            Image(systemName: "rectangle.portrait.and.arrow.right")
              .font(.system(size: narrow ? 10 : 11, weight: .semibold))
            Text("退出")
              .font(.system(size: narrow ? 10.6 : 11.5, weight: .medium))
          }
          .foregroundStyle(fg)
          .shadow(color: Accent.legibilityShadow(appearance), radius: 1.0, y: 0.5)
          .frame(width: narrow ? 56 : 68, height: 46)
          .nativeGlass(
            in: RoundedRectangle(cornerRadius: 14, style: .continuous),
            tint: tint,
            interactive: true,
            fallbackFill: fill,
            fallbackStroke: stroke,
            fallbackLineWidth: 0.7)
          .shadow(color: .clear, radius: 0)
          .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else {
          // Balanced centered capsule in expanded 344×322 settings (no clunky full-width banner).
          HStack(spacing: 6) {
            Image(systemName: "rectangle.portrait.and.arrow.right")
              .font(.system(size: 11.5, weight: .semibold))
            Text("退出日历")
              .font(.system(size: 12, weight: .medium))
          }
          .foregroundStyle(fg)
          .shadow(color: Accent.legibilityShadow(appearance), radius: 1.0, y: 0.5)
          .frame(width: 136, height: 34)
          .nativeGlass(
            in: Capsule(),
            tint: tint,
            interactive: true,
            fallbackFill: fill,
            fallbackStroke: stroke,
            fallbackLineWidth: 0.7)
          .shadow(color: .clear, radius: 0)
          .contentShape(Capsule())
        }
      }
    }
    .buttonStyle(BentoTileButtonStyle(radius: compactMode ? 14 : 17, dark: dark))
    .help("退出日历")
    .accessibilityLabel(Text("退出日历"))
  }
  var settings: some View {
    let toggleItems: [(Action, String, String)] = [
      (.contrast, "加深背景", "加深背景"),
      (.lock, "锁定位置", "锁定位置"),
      (.startup, "登录自启", "登录时自动启动"),
    ]
    return VStack(spacing: 0) {
      if compact {
        Spacer().frame(height: 5)
        GlassGroup(spacing: 7) {
          HStack(spacing: 7) {
            ForEach(toggleItems.indices, id: \.self) { i in
              bentoToggleTile(toggleItems[i].0, toggleItems[i].1, toggleItems[i].2)
            }
          }
        }
        .frame(width: contentW)
        Spacer().frame(height: 8)
        GlassGroup(spacing: 7) {
          HStack(spacing: 7) {
            bentoActionTile(.restore, "移回右上角", "恢复默认")
            bentoActionTile(.refresh, "立即刷新", refreshStatus)
            bentoExitControl(compactMode: true)
          }
        }
        .frame(width: contentW)
        Spacer(minLength: 6)
        settingsLegend
          .padding(.horizontal, contentW < 275 ? 9 : 12)
          .frame(height: 22)
          .nativeGlass(
            in: Capsule(),
            tint: appearance == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.10),
            interactive: false,
            fallbackFill: cardFill,
            fallbackStroke: cardStroke,
            fallbackLineWidth: 0.6)
          .frame(maxWidth: contentW)
          .shadow(color: .clear, radius: 0)
          .padding(.bottom, 6)
      } else {
        Spacer().frame(height: 8)
        GlassGroup(spacing: 8) {
          HStack(spacing: 8) {
            ForEach(toggleItems.indices, id: \.self) { i in
              bentoToggleTile(toggleItems[i].0, toggleItems[i].1, toggleItems[i].2)
            }
          }
        }
        .frame(width: contentW)
        Spacer().frame(height: 10)
        GlassGroup(spacing: 8) {
          HStack(spacing: 8) {
            bentoActionTile(.restore, "移回右上角", "恢复默认位置")
            bentoActionTile(.refresh, "立即刷新", refreshStatus)
          }
        }
        .frame(width: contentW)
        Spacer().frame(height: 12)
        bentoExitControl(compactMode: false)
        Spacer(minLength: 10)
        settingsLegend
          .padding(.horizontal, contentW < 275 ? 9 : 13)
          .frame(height: 24)
          .nativeGlass(
            in: Capsule(),
            tint: appearance == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.10),
            interactive: false,
            fallbackFill: cardFill,
            fallbackStroke: cardStroke,
            fallbackLineWidth: 0.6)
          .frame(maxWidth: contentW)
          .shadow(color: .clear, radius: 0)
        Text("北京时间 · 仅读取公开公告")
          .font(.system(size: 10.2, weight: .regular))
          .foregroundStyle(Accent.subtle(appearance).opacity(0.90))
          .shadow(color: Accent.legibilityShadow(appearance), radius: 1.1, x: 0, y: 0.5)
          .padding(.top, 7)
          .padding(.bottom, 10)
          .opacity(Double(max(0, (model.expansion - 0.45) / 0.55)))
      }
    }.frame(height: max(1, model.currentHeight - 42), alignment: .top)
  }
  private var settingsLegend: some View {
    HStack(spacing: contentW < 275 ? 3.5 : 5) {
      Marker(provider: .codex, secondary: false, size: 6.2)
      Text("自动")
      Text("·").opacity(0.45)
      Marker(provider: .codex, secondary: true, size: 6.2)
      Text("发重置卡")
      Text("·").opacity(0.45)
      Marker(provider: .gemini, secondary: false, size: 6.2)
      Text("Antigravity")
      Text("·").opacity(0.45)
      Text("每隔15分钟")
        .font(.system(size: 9.6, weight: .medium))
        .monospacedDigit()
    }
    .font(.system(size: contentW < 275 ? 8.8 : 9.8, weight: .medium))
    .lineLimit(1)
    .minimumScaleFactor(0.72)
    .allowsTightening(true)
    .foregroundStyle(Accent.subtle(appearance))
    .shadow(color: Accent.legibilityShadow(appearance), radius: 1.0, x: 0, y: 0.5)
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
        .shadow(color: Accent.legibilityShadow(appearance), radius: 1.4, x: 0, y: 0.7)
        .padding(.top, 9)
      Text("退出后会暂停提醒")
        .font(.system(size: 12.5, weight: .regular))
        .foregroundStyle(Accent.subtle(appearance))
        .shadow(color: Accent.legibilityShadow(appearance), radius: 1.2, x: 0, y: 0.6)
        .padding(.top, 4)
      Spacer()
      GlassGroup(spacing: 12) {
        HStack(spacing: 12) {
          let halfW = min(118, max(96, (contentW - 12) / 2))
          Button {
            model.send(.go(.main))
          } label: {
            Text("取消")
              .font(.system(size: 13, weight: .medium))
              .frame(width: halfW, height: 34)
              .controlFace(filled: true, radius: 17)
          }
          Button(role: .destructive) {
            model.send(.quit)
          } label: {
            Text("退出")
              .font(.system(size: 13, weight: .semibold))
              .foregroundStyle(Accent.ink)
              .shadow(color: .clear, radius: 0)
              .frame(width: halfW, height: 34)
              .nativeGlass(
                in: Capsule(),
                tint: Accent.coral.opacity(0.88),
                interactive: true,
                fallbackFill: Accent.coral,
                fallbackStroke: .white.opacity(0.32),
                fallbackLineWidth: 0.6)
          }
        }
      }.padding(.bottom, compact ? 16 : 22)
    }.frame(height: max(1, model.currentHeight - 42))
  }
}

private struct BentoTileButtonStyle: ButtonStyle {
  let radius: CGFloat
  let dark: Bool
  @Environment(\.accessibilityReduceMotion) var still
  func makeBody(configuration: Configuration) -> some View {
    BentoTileHoverBody(configuration: configuration, radius: radius, dark: dark, still: still)
  }
}
private struct BentoTileHoverBody: View {
  let configuration: ButtonStyle.Configuration
  let radius: CGFloat
  let dark: Bool
  let still: Bool
  @Environment(\.isEnabled) var enabled
  @Environment(\.nativeGlassEnabled) var nativeGlass
  private typealias HoverState = SwiftUI.State<Bool>
  @HoverState private var hover: Bool = false
  var body: some View {
    let useNative: Bool = {
      if #available(macOS 26.0, *) { return nativeGlass }
      return false
    }()
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    configuration.label
      .overlay(
        shape
          .fill((dark ? Color.white : Color.primary).opacity(
            useNative
              ? (hover ? (dark ? 0.05 : 0.03) : 0)
              : (configuration.isPressed ? (dark ? 0.12 : 0.08) : hover ? (dark ? 0.06 : 0.04) : 0)
          ))
          .allowsHitTesting(false)
      )
      .overlay(
        shape
          .strokeBorder(
            Color.white.opacity(!useNative && hover && dark ? 0.22 : 0),
            lineWidth: 0.7
          )
          .allowsHitTesting(false)
      )
      .scaleEffect(configuration.isPressed && !still && !useNative ? 0.975 : 1)
      .pointingHandCursor(active: enabled)
      .onHover { hover = $0 }
      .animation(still ? nil : .easeOut(duration: 0.13), value: hover)
      .animation(still || useNative ? nil : .easeOut(duration: 0.10), value: configuration.isPressed)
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
