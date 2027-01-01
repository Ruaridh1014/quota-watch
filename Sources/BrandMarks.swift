import AppKit
import SwiftUI

// Crisp geometric OpenAI / Codex 6-petal interwoven blossom knot.
struct CodexLogoShape: Shape {
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height)
    let cx = rect.midX
    let cy = rect.midY
    var path = Path()
    // 6-petal radial knot using rotated rounded loops for crisp legibility down to 6pt.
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

// Concave 4-point Gemini sparkle.
struct GeminiLogoShape: Shape {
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

struct BrandMark: View {
  let provider: Provider
  var color: Color
  var size: CGFloat = 12
  var outlined: Bool = false
  var lineWidth: CGFloat? = nil
  var body: some View {
    Group {
      if provider == .codex {
        CodexLogoShape()
          .stroke(color, style: StrokeStyle(lineWidth: lineWidth ?? max(0.85, size * 0.125), lineCap: .round, lineJoin: .round))
      } else if outlined {
        GeminiLogoShape()
          .stroke(color, style: StrokeStyle(lineWidth: lineWidth ?? max(0.9, size * 0.14), lineJoin: .round))
      } else {
        GeminiLogoShape().fill(color)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

// Dual-source header switcher: shows active brand name inline ([ Codex | ✦ ] or [ ❀ | Antigravity ])
// when width permits so users immediately recognize each icon. Inactive provider glows & pulses on new notices.
struct ProviderSwitcher: View {
  let active: Provider
  let unreadCodex: Bool
  let unreadGemini: Bool
  var showLabel: Bool = true
  let onSelect: (Provider) -> Void
  @Environment(\.accessibilityReduceMotion) var still
  @Environment(\.colorScheme) var scheme
  @Namespace private var thumbSpace

  var body: some View {
    HStack(spacing: 1.5) {
      segment(.codex)
      segment(.gemini)
    }
    .padding(2)
    .frame(height: 24)
    .nativeGlass(
      in: Capsule(),
      tint: (scheme == .dark ? Color.black : Color.primary).opacity(scheme == .dark ? 0.34 : 0.08),
      interactive: false,
      fallbackFill: (scheme == .dark ? Color.black : Color.primary).opacity(scheme == .dark ? 0.40 : 0.10),
      fallbackStroke: (scheme == .dark ? Color.white : Color.primary).opacity(0.30),
      fallbackLineWidth: 0.65)
    .shadow(color: .clear, radius: 0)
    .animation(still ? nil : .spring(response: 0.24, dampingFraction: 0.86), value: active)
  }

  private func segment(_ provider: Provider) -> some View {
    let selected = active == provider
    let alerting = (provider == .codex ? unreadCodex : unreadGemini) && !selected
    let tint = provider == .codex ? Accent.sky : Accent.gemini
    let expanded = selected && showLabel

    return Button {
      onSelect(provider)
    } label: {
      Group {
        if alerting {
          AlertingSegmentLabel(
            provider: provider,
            tint: tint,
            still: still
          )
        } else {
          HStack(spacing: 3.5) {
            BrandMark(
              provider: provider,
              color: selected ? tint : (scheme == .dark ? Color.white : Color.primary).opacity(0.82),
              size: provider == .codex ? 11.2 : 11.5,
              lineWidth: provider == .codex ? 1.25 : nil
            )
            if expanded {
              Text(provider.title)
                .font(.system(size: provider == .codex ? 11 : 10.5, weight: .semibold))
                .tracking(-0.1)
                .foregroundStyle(Accent.label(scheme))
                .fixedSize(horizontal: true, vertical: false)
                .shadow(color: Accent.legibilityShadow(scheme), radius: 0.9, y: 0.4)
            }
          }
          .padding(.horizontal, expanded ? 7 : 0)
          .frame(minWidth: 22.5, minHeight: 20, maxHeight: 20)
          .fixedSize(horizontal: true, vertical: false)
          .background {
            if selected {
              Capsule()
                .fill(Color.clear)
                .nativeGlass(
                  in: Capsule(),
                  tint: scheme == .dark ? Color.white.opacity(0.18) : Color.white.opacity(0.78),
                  interactive: true,
                  fallbackFill: scheme == .dark ? Color.white.opacity(0.20) : Color.white.opacity(0.92),
                  fallbackStroke: .white.opacity(scheme == .dark ? 0.42 : 0.55),
                  fallbackLineWidth: 0.55)
                .matchedGeometryEffect(id: "providerThumb", in: thumbSpace)
            }
          }
        }
      }
      .contentShape(Rectangle())
    }
    .accessibilityLabel(Text(provider.title + (alerting ? " 有新消息" : "")))
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

// Isolated pulsing view that only exists while an inactive provider has an unread notice,
// ensuring CoreAnimation cleanly tears down the repeating animation the moment it unmounts.
private struct AlertingSegmentLabel: View {
  let provider: Provider
  let tint: Color
  let still: Bool
  private typealias PulseState = SwiftUI.State<Bool>
  @PulseState private var pulse: Bool = false

  var body: some View {
    HStack(spacing: 3.5) {
      BrandMark(
        provider: provider,
        color: tint.opacity(still ? 1 : (pulse ? 1 : 0.72)),
        size: provider == .codex ? 11.2 : 11.5,
        lineWidth: provider == .codex ? 1.25 : nil
      )
    }
    .frame(minWidth: 22.5, minHeight: 20, maxHeight: 20)
    .fixedSize(horizontal: true, vertical: false)
    .background {
      Capsule()
        .fill(tint.opacity(still ? 0.30 : (pulse ? 0.42 : 0.14)))
        .overlay(
          Capsule().strokeBorder(
            tint.opacity(still ? 0.92 : (pulse ? 1.0 : 0.40)), lineWidth: 1.0)
        )
        .shadow(color: tint.opacity(still ? 0.65 : (pulse ? 0.85 : 0.25)), radius: pulse ? 5 : 2)
    }
    .overlay(alignment: .topTrailing) {
      Circle()
        .fill(tint)
        .frame(width: 4.5, height: 4.5)
        .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 0.5))
        .offset(x: -1.5, y: 1.5)
        .opacity(still ? 1 : (pulse ? 1 : 0.45))
    }
    .onAppear {
      guard !still else { return }
      withAnimation(.easeInOut(duration: 0.95).repeatForever(autoreverses: true)) {
        pulse = true
      }
    }
  }
}

// Core Graphics helpers to draw crisp vector OpenAI/Gemini marks on the mini calendar leaf.
enum BrandLeafBadge {
  static func drawGeminiStar(cg: CGContext, cx: CGFloat, cy: CGFloat, size: CGFloat, color: NSColor) {
    let r = size / 2
    let inner = r * 0.28
    cg.saveGState()
    cg.setFillColor(color.cgColor)
    cg.beginPath()
    cg.move(to: CGPoint(x: cx, y: cy - r))
    cg.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + inner, y: cy - inner))
    cg.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx + inner, y: cy + inner))
    cg.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - inner, y: cy + inner))
    cg.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx - inner, y: cy - inner))
    cg.closePath()
    cg.fillPath()
    cg.restoreGState()
  }
}
