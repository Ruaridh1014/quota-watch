import AppKit
import CoreText

func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
  CGRect(x: x, y: y, width: w, height: h)
}

typealias Ink = NSColor
struct LeafPainter {
  let cg: CGContext
  func path(_ b: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: b, cornerWidth: radius, cornerHeight: radius, transform: nil)
  }
  func fill(_ b: CGRect, _ r: CGFloat, _ color: Ink) {
    cg.setFillColor(color.cgColor)
    if r == 0 {
      cg.fill(b)
    } else {
      cg.addPath(path(b, r))
      cg.fillPath()
    }
  }
  func outline(_ b: CGRect, _ r: CGFloat, _ ink: Ink, _ width: CGFloat) {
    cg.setStrokeColor(ink.cgColor)
    cg.setLineWidth(width)
    cg.addPath(path(b, r))
    cg.strokePath()
  }
  func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: Ink) {
    cg.setFillColor(ink.cgColor)
    cg.fillEllipse(in: box(x - r, y - r, r * 2, r * 2))
  }
  func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: Ink, _ width: CGFloat) {
    cg.setStrokeColor(ink.cgColor)
    cg.setLineWidth(width)
    cg.strokeEllipse(in: box(x - r, y - r, r * 2, r * 2))
  }
  func gradient(_ b: CGRect, _ radius: CGFloat, _ a: Ink, _ z: Ink) {
    guard
      let stops = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: [a.cgColor, z.cgColor] as CFArray, locations: nil)
    else { return }
    cg.saveGState()
    cg.addPath(path(b, radius))
    cg.clip()
    cg.drawLinearGradient(stops, start: b.origin, end: CGPoint(x: b.maxX, y: b.maxY), options: [])
    cg.restoreGState()
  }
  func text(
    _ b: CGRect, _ string: String, _ size: CGFloat, _ weight: NSFont.Weight, _ ink: Ink,
    _ alignment: NSTextAlignment = .left, rounded: Bool = false
  ) {
    guard !string.isEmpty else { return }
    var font = NSFont.systemFont(ofSize: size, weight: weight)
    if rounded, let descriptor = font.fontDescriptor.withDesign(.rounded) {
      font = NSFont(descriptor: descriptor, size: size) ?? font
    }
    let line = CTLineCreateWithAttributedString(
      NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: ink]))
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    let factor = min(1, b.width / max(1, width))
    let dx =
      alignment == .center
      ? (b.width - width * factor) / 2 : alignment == .right ? b.width - width * factor : 0
    let scale = abs(cg.ctm.d)
    let y =
      b.midY + (font.capHeight / 2 + (string.utf8.allSatisfy { $0 < 128 } ? 0 : 0.25)) * factor
    cg.saveGState()
    cg.clip(to: b)
    cg.translateBy(x: b.minX + dx, y: (y * scale).rounded() / scale)
    cg.scaleBy(x: factor, y: -factor)
    cg.textMatrix = .identity
    cg.textPosition = .zero
    CTLineDraw(line, cg)
    cg.restoreGState()
  }
  func center(
    _ r: CGRect, _ label: String, _ size: CGFloat, _ weight: NSFont.Weight, _ ink: Ink,
    rounded: Bool = false
  ) {
    text(r, label, size, weight, ink, .center, rounded: rounded)
  }
  // A miniature calendar leaf styled in muted slate-titanium and pearl paper
  // aligned cleanly inside the 54×60 footer slot.
  func leaf(_ n: Notice?, _ y: CGFloat) {
    let x: CGFloat = 2
    let width: CGFloat = 50
    let body = box(x, y, width, 48)
    let paperTop = Ink(srgbRed: 0.965, green: 0.975, blue: 0.99, alpha: 0.95)
    let paperBot = Ink(srgbRed: 0.855, green: 0.892, blue: 0.94, alpha: 0.92)
    let slateTop = Ink(srgbRed: 0.25, green: 0.34, blue: 0.46, alpha: 1)
    let slateBot = Ink(srgbRed: 0.13, green: 0.19, blue: 0.28, alpha: 1)
    let printColor = Ink(srgbRed: 0.07, green: 0.10, blue: 0.16, alpha: 1)
    cg.saveGState()
    cg.setShadow(
      offset: CGSize(width: 0, height: -1.5), blur: 3.5,
      color: Ink.black.withAlphaComponent(0.14).cgColor)
    fill(box(x + 0.5, y + 2.5, width - 1, 47.5), 11, slateBot.withAlphaComponent(0.32))
    cg.restoreGState()
    gradient(body, 11, paperTop, paperBot)
    cg.saveGState()
    cg.addPath(path(body, 11))
    cg.clip()
    gradient(box(x, y, width, 15), 0, slateTop, slateBot)
    cg.restoreGState()
    outline(body.insetBy(dx: 0.4, dy: 0.4), 10.6, .white.withAlphaComponent(0.62), 0.75)
    for dx: CGFloat in [10, 40] {
      fill(box(x + dx - 1.4, y - 2.2, 2.8, 7.2), 1.4, slateBot.withAlphaComponent(0.88))
      fill(box(x + dx - 1.0, y - 1.8, 0.9, 5.0), 0.45, .white.withAlphaComponent(0.70))
    }
    guard let n else {
      fill(box(x + 16, y + 30.5, 18, 2.2), 1.1, printColor.withAlphaComponent(0.86))
      return
    }
    let d = Day(n.eventTime)
    let a = n.dateOnly ? n.start.map(Day.init) ?? d : d
    let m = a.month == d.month ? "\(d.month)月" : "\(a.month)–\(d.month)月"
    center(box(x + 9, y + 0.5, 32, 14), m, 8.8, .semibold, .white)
    let label = a == d ? String(format: "%02d", d.day) : "\(a.day)–\(d.day)"
    center(
      box(x + 2, y + 15, 46, 32), label, a == d ? 22 : 13.5, .semibold, printColor, rounded: true)
    guard !n.dateOnly else { return }
    let cx = x + 44.5
    let cy = y + 44
    dot(cx, cy, 9.6, printColor)
    ring(cx, cy, 8.6, .white.withAlphaComponent(0.92), 0.95)
    let t = Int(rc_minute(n.eventTime.ticks))
    let minutes = CGFloat(t % 60)
    let hands: [(CGFloat, CGFloat)] = [
      (minutes / 5, 6), (CGFloat((t / 60) % 12) + minutes / 60, 4),
    ]
    for (h, len) in hands {
      let a = h * .pi / 6
      cg.setLineWidth(1.4)
      cg.setLineCap(.round)
      cg.setStrokeColor(Ink.white.cgColor)
      cg.move(to: CGPoint(x: cx, y: cy))
      cg.addLine(to: CGPoint(x: cx + len * sin(a), y: cy - len * cos(a)))
      cg.strokePath()
    }
  }
  // Gemini / Antigravity miniature calendar leaf styled in muted iris-violet and pearl paper.
  func geminiLeaf(_ n: GeminiNotice?, _ y: CGFloat) {
    let x: CGFloat = 2
    let width: CGFloat = 50
    let body = box(x, y, width, 48)
    let paperTop = Ink(srgbRed: 0.965, green: 0.97, blue: 0.995, alpha: 0.95)
    let paperBot = Ink(srgbRed: 0.885, green: 0.875, blue: 0.95, alpha: 0.92)
    let irisTop = Ink(srgbRed: 0.31, green: 0.28, blue: 0.46, alpha: 1)
    let irisBot = Ink(srgbRed: 0.17, green: 0.15, blue: 0.28, alpha: 1)
    let printColor = Ink(srgbRed: 0.08, green: 0.09, blue: 0.16, alpha: 1)
    cg.saveGState()
    cg.setShadow(
      offset: CGSize(width: 0, height: -1.5), blur: 3.5,
      color: Ink.black.withAlphaComponent(0.14).cgColor)
    fill(box(x + 0.5, y + 2.5, width - 1, 47.5), 11, irisBot.withAlphaComponent(0.32))
    cg.restoreGState()
    gradient(body, 11, paperTop, paperBot)
    cg.saveGState()
    cg.addPath(path(body, 11))
    cg.clip()
    gradient(box(x, y, width, 15), 0, irisTop, irisBot)
    cg.restoreGState()
    outline(body.insetBy(dx: 0.4, dy: 0.4), 10.6, .white.withAlphaComponent(0.62), 0.75)
    for dx: CGFloat in [10, 40] {
      fill(box(x + dx - 1.4, y - 2.2, 2.8, 7.2), 1.4, irisBot.withAlphaComponent(0.88))
      fill(box(x + dx - 1.0, y - 1.8, 0.9, 5.0), 0.45, .white.withAlphaComponent(0.70))
    }
    guard let n else {
      fill(box(x + 16, y + 30.5, 18, 2.2), 1.1, printColor.withAlphaComponent(0.86))
      return
    }
    let d = Day(n.published)
    center(box(x + 9, y + 0.5, 32, 14), "\(d.month)月", 8.8, .semibold, .white)
    center(
      box(x + 2, y + 15, 46, 32), String(format: "%02d", d.day), 22, .semibold, printColor,
      rounded: true)
    let cx = x + 44.5
    let cy = y + 44
    dot(cx, cy, 9.6, printColor)
    ring(cx, cy, 8.6, .white.withAlphaComponent(0.92), 0.95)
    BrandLeafBadge.drawGeminiStar(cg: cg, cx: cx, cy: cy, size: 10, color: .white)
  }
}
