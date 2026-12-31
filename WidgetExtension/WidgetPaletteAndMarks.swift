import SwiftUI

enum WidgetPalette {
  static let pearl = Color(red: 0.955, green: 0.968, blue: 0.99)
  static let skyDark = Color(red: 0.54, green: 0.80, blue: 1.0)
  static let skyLight = Color(red: 0.16, green: 0.29, blue: 0.46)
  static let sunDark = Color(red: 0.97, green: 0.80, blue: 0.42)
  static let sunLight = Color(red: 0.58, green: 0.42, blue: 0.14)
  static let geminiDark = Color(red: 0.76, green: 0.69, blue: 1.0)
  static let geminiLight = Color(red: 0.36, green: 0.27, blue: 0.64)
  static let ink = Color(red: 0.06, green: 0.088, blue: 0.14)

  static func primary(_ scheme: ColorScheme) -> Color {
    scheme == .dark ? Color.white : Color(red: 0.05, green: 0.08, blue: 0.13)
  }
  static func secondary(_ scheme: ColorScheme) -> Color {
    scheme == .dark
      ? Color.white.opacity(0.84)
      : Color(red: 0.08, green: 0.12, blue: 0.20).opacity(0.72)
  }
  static func accent(_ provider: Provider, _ scheme: ColorScheme) -> Color {
    if provider == .gemini { return scheme == .dark ? geminiDark : geminiLight }
    return scheme == .dark ? skyDark : skyLight
  }
  static func cardAccent(_ scheme: ColorScheme) -> Color {
    scheme == .dark ? sunDark : sunLight
  }
  static func divider(_ scheme: ColorScheme) -> Color {
    (scheme == .dark ? Color.white : Color.primary).opacity(scheme == .dark ? 0.18 : 0.12)
  }
  static func pillFill(_ scheme: ColorScheme) -> Color {
    (scheme == .dark ? Color.white : Color.primary).opacity(scheme == .dark ? 0.14 : 0.08)
  }
  static func pillStroke(_ scheme: ColorScheme) -> Color {
    (scheme == .dark ? Color.white : Color.primary).opacity(scheme == .dark ? 0.22 : 0.14)
  }
}

struct WidgetCodexShape: Shape {
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height)
    let cx = rect.midX
    let cy = rect.midY
    var path = Path()
    let petalOffset = s * 0.21
    let petalW = s * 0.34
    let petalH = s * 0.56
    for i in 0..<6 {
      let angle = CGFloat(i) * (.pi / 3)
      var loop = Path(
        roundedRect: CGRect(x: -petalW / 2, y: -petalH / 2 - petalOffset, width: petalW, height: petalH),
        cornerSize: CGSize(width: petalW / 2, height: petalW / 2))
      var t = CGAffineTransform.identity
      t = t.translatedBy(x: cx, y: cy)
      t = t.rotated(by: angle)
      loop = loop.applying(t)
      path.addPath(loop)
    }
    return path
  }
}

struct WidgetGeminiShape: Shape {
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height)
    let ox = rect.midX - s / 2
    let oy = rect.midY - s / 2
    let c = s * 0.5
    let inner = s * 0.145
    var p = Path()
    p.move(to: CGPoint(x: ox + c, y: oy))
    p.addQuadCurve(to: CGPoint(x: ox + s, y: oy + c), control: CGPoint(x: ox + c + inner, y: oy + c - inner))
    p.addQuadCurve(to: CGPoint(x: ox + c, y: oy + s), control: CGPoint(x: ox + c + inner, y: oy + c + inner))
    p.addQuadCurve(to: CGPoint(x: ox, y: oy + c), control: CGPoint(x: ox + c - inner, y: oy + c + inner))
    p.addQuadCurve(to: CGPoint(x: ox + c, y: oy), control: CGPoint(x: ox + c - inner, y: oy + c - inner))
    p.closeSubpath()
    return p
  }
}

struct WidgetBrandMark: View {
  let provider: Provider
  let color: Color
  var size: CGFloat = 13
  var outlined = false
  var lineWidth: CGFloat? = nil

  var body: some View {
    Group {
      if provider == .codex {
        WidgetCodexShape()
          .stroke(
            color,
            style: StrokeStyle(
              lineWidth: lineWidth ?? max(0.85, size * 0.125),
              lineCap: .round,
              lineJoin: .round))
      } else if outlined {
        WidgetGeminiShape()
          .stroke(
            color,
            style: StrokeStyle(
              lineWidth: lineWidth ?? max(0.9, size * 0.14),
              lineJoin: .round))
      } else {
        WidgetGeminiShape().fill(color)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

struct WidgetMiniLeaf: View {
  let provider: Provider
  let monthLabel: String?
  let dayLabel: String?
  var isCard = false
  var width: CGFloat = 42
  var height: CGFloat = 40

  var body: some View {
    let isGem = provider == .gemini
    let topColors =
      isCard
      ? [Color(red: 0.64, green: 0.48, blue: 0.18), Color(red: 0.40, green: 0.28, blue: 0.08)]
      : isGem
        ? [Color(red: 0.31, green: 0.28, blue: 0.46), Color(red: 0.17, green: 0.15, blue: 0.28)]
        : [Color(red: 0.25, green: 0.34, blue: 0.46), Color(red: 0.13, green: 0.19, blue: 0.28)]
    let paperColors =
      isCard
      ? [Color(red: 0.99, green: 0.975, blue: 0.93), Color(red: 0.94, green: 0.885, blue: 0.77)]
      : isGem
        ? [Color(red: 0.965, green: 0.97, blue: 0.995), Color(red: 0.885, green: 0.875, blue: 0.95)]
        : [Color(red: 0.965, green: 0.975, blue: 0.99), Color(red: 0.855, green: 0.892, blue: 0.94)]
    let hasDate = !(dayLabel ?? "").isEmpty

    ZStack(alignment: .topLeading) {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(colors: paperColors, startPoint: .topLeading, endPoint: .bottomTrailing))
        .shadow(color: .black.opacity(0.18), radius: 3, y: 1.5)
        .overlay(alignment: .top) {
          LinearGradient(colors: topColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .frame(height: height * 0.32)
        }
        .clipShape(RoundedRectangle(cornerRadius: 9.5, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 9.5, style: .continuous)
            .strokeBorder(.white.opacity(0.62), lineWidth: 0.65)
        }
        .frame(width: width, height: height)
        .offset(y: 2)

      // Top binding rings
      ForEach([0.22, 0.72], id: \.self) { ratio in
        Capsule()
          .fill(topColors[1].opacity(0.92))
          .frame(width: 2.5, height: 6)
          .overlay(
            Capsule().fill(.white.opacity(0.65)).frame(width: 0.8, height: 4).offset(x: -0.3)
          )
          .offset(x: width * ratio, y: 0)
      }

      if hasDate, let m = monthLabel, let d = dayLabel {
        VStack(spacing: 0) {
          Text(m)
            .font(.system(size: width > 42 ? 8 : 7, weight: .semibold))
            .foregroundStyle(.white)
            .frame(height: height * 0.32)
          Text(d)
            .font(.system(size: d.count > 2 ? 11.5 : (width > 42 ? 17.5 : 15), weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(WidgetPalette.ink)
            .minimumScaleFactor(0.75)
            .frame(height: height * 0.68)
        }
        .frame(width: width, height: height)
        .offset(y: 2)
      } else {
        RoundedRectangle(cornerRadius: 1.1)
          .fill(WidgetPalette.ink.opacity(0.86))
          .frame(width: width * 0.36, height: 2.2)
          .offset(x: width * 0.32, y: height * 0.64)
      }

      if hasDate {
        ZStack {
          Circle().fill(WidgetPalette.ink)
          Circle().strokeBorder(.white.opacity(0.92), lineWidth: 0.9)
          if isGem {
            WidgetGeminiShape()
              .fill(.white)
              .frame(width: 8, height: 8)
          } else {
            Image(systemName: "clock.fill")
              .font(.system(size: 8.5, weight: .semibold))
              .foregroundStyle(.white)
          }
        }
        .frame(width: 15, height: 15)
        .offset(x: width - 9, y: height - 9)
      }
    }
    .frame(width: width + (hasDate ? 6 : 0), height: height + 2, alignment: .topLeading)
    .accessibilityHidden(true)
  }
}
