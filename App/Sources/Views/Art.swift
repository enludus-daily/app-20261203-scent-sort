import SwiftUI

// 題材の現物を部品にする：作業台の大理石・窓の光・棚の小瓶 → 背景、試験管のような小瓶 → 瓶、金のふたの香水瓶 → 仕上げ。
// 動かない絵は Canvas で 1 回だけ描く（毎こま描き直さない）。

/// 調香室の背景：上は窓の光と棚、下は白い大理石の作業台
struct StudioBackground: View {
    var tableTop: CGFloat = 0.34
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            // 壁と窓の光
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Theme.window, Theme.paper]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * tableTop)))
            // 斜めに差す光の帯
            for i in 0..<3 {
                var p = Path()
                let x0 = w * (0.08 + Double(i) * 0.2)
                p.move(to: CGPoint(x: x0, y: 0))
                p.addLine(to: CGPoint(x: x0 + w * 0.12, y: 0))
                p.addLine(to: CGPoint(x: x0 + w * 0.55, y: h))
                p.addLine(to: CGPoint(x: x0 + w * 0.36, y: h))
                p.closeSubpath()
                ctx.fill(p, with: .color(Color.white.opacity(0.22 - Double(i) * 0.05)))
            }
            // 棚と小瓶のシルエット
            let shelfY = h * tableTop * 0.62
            ctx.fill(Path(CGRect(x: 0, y: shelfY, width: w, height: 3)), with: .color(Theme.gold.opacity(0.35)))
            var x = 14.0
            var k = 0
            while x < w - 10 {
                let bw = 12.0 + Double((k * 7) % 5) * 2
                let bh = 22.0 + Double((k * 11) % 4) * 6
                let fam = (k * 5) % Catalog.families.count
                let c = Catalog.families[fam].rgb
                let rect = CGRect(x: x, y: shelfY - bh, width: bw, height: bh)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Color(red: c.0, green: c.1, blue: c.2).opacity(0.28)))
                ctx.stroke(Path(roundedRect: rect, cornerRadius: 3), with: .color(Theme.glass.opacity(0.35)), lineWidth: 0.6)
                ctx.fill(Path(CGRect(x: x + bw * 0.3, y: shelfY - bh - 4, width: bw * 0.4, height: 4)), with: .color(Theme.gold.opacity(0.4)))
                x += bw + 9 + Double((k * 3) % 4) * 4
                k += 1
            }
            // 大理石の台
            let top = h * tableTop
            ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top)), with: .linearGradient(
                Gradient(colors: [Theme.marble, Theme.paper]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: w, y: h)))
            ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: 1)), with: .color(Theme.gold.opacity(0.4)))
            // 大理石の筋（決まった形）
            for i in 0..<7 {
                var p = Path()
                let y0 = top + (h - top) * (0.1 + Double(i) * 0.13)
                p.move(to: CGPoint(x: -10, y: y0))
                p.addCurve(to: CGPoint(x: w + 10, y: y0 + Double((i % 3) - 1) * 40),
                           control1: CGPoint(x: w * 0.3, y: y0 - 30 + Double(i * 9 % 25)),
                           control2: CGPoint(x: w * 0.7, y: y0 + 34 - Double(i * 13 % 30)))
                ctx.stroke(p, with: .color(Theme.vein.opacity(0.35 - Double(i % 3) * 0.08)), lineWidth: i % 2 == 0 ? 0.8 : 0.5)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 小瓶の形（上に口の縁、下は丸い）
struct VialShape: Shape {
    func path(in r: CGRect) -> Path {
        let lip: CGFloat = max(4, r.width * 0.08)
        var p = Path()
        let body = CGRect(x: r.minX + lip * 0.4, y: r.minY + lip, width: r.width - lip * 0.8, height: r.height - lip)
        let rad = body.width / 2
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + lip * 0.6))
        p.addLine(to: CGPoint(x: body.maxX, y: body.minY))
        p.addLine(to: CGPoint(x: body.maxX, y: body.maxY - rad))
        p.addArc(center: CGPoint(x: body.midX, y: body.maxY - rad), radius: rad, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: body.minX, y: body.minY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + lip * 0.6))
        p.closeSubpath()
        return p
    }
}

/// 小瓶の中（層を入れる部分）
struct VialInner: Shape {
    func path(in r: CGRect) -> Path {
        let lip: CGFloat = max(4, r.width * 0.08)
        let body = CGRect(x: r.minX + lip * 0.4 + 2.5, y: r.minY + lip + 2, width: r.width - lip * 0.8 - 5, height: r.height - lip - 4.5)
        return Path(roundedRect: body, cornerRadii: RectangleCornerRadii(topLeading: 1, bottomLeading: body.width / 2, bottomTrailing: body.width / 2, topTrailing: 1))
    }
}

/// 1 本の小瓶。層は下から積み、注ぐと 0.4 秒で満ちる
struct VialView: View {
    let layers: [Layer]
    var selected = false
    var pure = false
    var hinted = false
    var shaking = false
    var pouringIn: Int?

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let lip = max(4, w * 0.08)
            let innerH = h - lip - 4.5
            let layerH = innerH * 0.94 / CGFloat(vialCapacity)
            ZStack(alignment: .bottom) {
                // ガラスの地
                VialShape().fill(Color.white.opacity(0.55))
                // 層
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ForEach(Array(layers.enumerated().reversed()), id: \.offset) { i, layer in
                        LayerSlab(layer: layer, isTop: i == layers.count - 1, below: i > 0 ? layers[i - 1].scent : nil)
                            .frame(height: layerH)
                            .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                    }
                }
                .padding(.bottom, 2.5)
                .frame(width: w, height: h)
                .clipShape(VialInner())
                // 注ぐ流れ
                if let s = pouringIn {
                    PourStream(color: Theme.scent(s))
                        .frame(width: max(3, w * 0.12), height: h * 0.9)
                        .offset(y: -h * 0.05)
                }
                // ガラスの線と光（Canvas で 1 回）
                Canvas { ctx, size in
                    let rect = CGRect(origin: .zero, size: size)
                    ctx.stroke(VialShape().path(in: rect.insetBy(dx: 0.5, dy: 0.5)), with: .color(Theme.glass.opacity(0.9)), lineWidth: 1.1)
                    var hl = Path()
                    hl.move(to: CGPoint(x: size.width * 0.24, y: lip + 8))
                    hl.addLine(to: CGPoint(x: size.width * 0.24, y: size.height * 0.78))
                    ctx.stroke(hl, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: max(2, size.width * 0.07), lineCap: .round))
                    var hl2 = Path()
                    hl2.move(to: CGPoint(x: size.width * 0.78, y: lip + 14))
                    hl2.addLine(to: CGPoint(x: size.width * 0.78, y: size.height * 0.4))
                    ctx.stroke(hl2, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                }
                .allowsHitTesting(false)
            }
        }
        .background(alignment: .bottom) {
            // 台の上の影（選ぶと離れる）
            Ellipse().fill(Theme.ink.opacity(selected ? 0.06 : 0.12))
                .frame(height: 8).scaleEffect(x: selected ? 0.7 : 1).offset(y: selected ? 4 + 18 : 4)
        }
        .overlay(alignment: .top) {
            if pure {
                // そろった瓶の小さな金の札
                Circle().fill(Theme.gold).frame(width: 9, height: 9)
                    .overlay(Circle().stroke(Theme.paper, lineWidth: 1.5))
                    .offset(y: -12)
            }
        }
        .overlay {
            if hinted {
                VialShape().stroke(Theme.gold, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            }
        }
        .offset(y: selected ? -18 : 0)
        .offset(x: shaking ? 4 : 0)
        .animation(.spring(response: 0.3, dampingFraction: 0.62), value: selected)
        .animation(.easeOut(duration: 0.4), value: layers)
        .animation(shaking ? .interpolatingSpring(stiffness: 900, damping: 8) : .default, value: shaking)
    }
}

/// 1 層。上の境目は、下の層の色とふわっとにじむ
struct LayerSlab: View {
    let layer: Layer
    let isTop: Bool
    let below: Int?

    var body: some View {
        let c = Theme.scent(layer.scent)
        ZStack {
            LinearGradient(colors: [c.opacity(0.88), c], startPoint: .top, endPoint: .bottom)
            if let b = below, b != layer.scent {
                // 下の層との境目のにじみ
                LinearGradient(colors: [.clear, Theme.scent(b).opacity(0.45)], startPoint: .center, endPoint: .bottom)
            }
            if isTop {
                // 液面のつや
                VStack {
                    Rectangle().fill(Color.white.opacity(0.5)).frame(height: 2)
                    Spacer()
                }
            }
            if layer.cloudy {
                // 濁り：灰色のもや＋細かい点
                Rectangle().fill(Color(red: 0.55, green: 0.52, blue: 0.5).opacity(0.38))
                Canvas { ctx, size in
                    var rng = SeededRandom(seed: UInt64(layer.scent + 3))
                    for _ in 0..<18 {
                        let x = Double(rng.next() % 1000) / 1000 * size.width
                        let y = Double(rng.next() % 1000) / 1000 * size.height
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.2, height: 2.2)), with: .color(Theme.ink.opacity(0.28)))
                    }
                }
            }
        }
    }
}

/// 注ぐ流れ（とろりと落ちる。0.4 秒で消える）
struct PourStream: View {
    let color: Color
    @State private var grown = false
    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: [color.opacity(0.2), color], startPoint: .top, endPoint: .bottom))
            .scaleEffect(x: 1, y: grown ? 1 : 0.05, anchor: .top)
            .onAppear { withAnimation(.easeIn(duration: 0.22)) { grown = true } }
            .allowsHitTesting(false)
    }
}

/// 仕上げの香水瓶（6 つの形。金のふた）。香りは下から ラスト・ミドル・トップ
struct FlaskShape: Shape {
    var style: Int
    func path(in r: CGRect) -> Path {
        let neckH = r.height * 0.18
        let body = CGRect(x: r.minX, y: r.minY + neckH, width: r.width, height: r.height - neckH)
        var p = Path()
        let neck = CGRect(x: r.midX - r.width * 0.16, y: r.minY, width: r.width * 0.32, height: neckH + 2)
        p.addRoundedRect(in: neck, cornerSize: CGSize(width: 2, height: 2))
        switch style % 6 {
        case 1: // 背の高い
            p.addRoundedRect(in: body.insetBy(dx: r.width * 0.12, dy: 0), cornerSize: CGSize(width: 10, height: 10))
        case 2: // 切子（八角）
            let b = body
            let c = b.width * 0.22
            p.move(to: CGPoint(x: b.minX + c, y: b.minY))
            p.addLine(to: CGPoint(x: b.maxX - c, y: b.minY))
            p.addLine(to: CGPoint(x: b.maxX, y: b.minY + c))
            p.addLine(to: CGPoint(x: b.maxX, y: b.maxY - c))
            p.addLine(to: CGPoint(x: b.maxX - c, y: b.maxY))
            p.addLine(to: CGPoint(x: b.minX + c, y: b.maxY))
            p.addLine(to: CGPoint(x: b.minX, y: b.maxY - c))
            p.addLine(to: CGPoint(x: b.minX, y: b.minY + c))
            p.closeSubpath()
        case 3: // しずく
            p.move(to: CGPoint(x: body.midX, y: body.minY))
            p.addCurve(to: CGPoint(x: body.midX, y: body.maxY), control1: CGPoint(x: body.maxX + body.width * 0.25, y: body.midY), control2: CGPoint(x: body.maxX, y: body.maxY))
            p.addCurve(to: CGPoint(x: body.midX, y: body.minY), control1: CGPoint(x: body.minX, y: body.maxY), control2: CGPoint(x: body.minX - body.width * 0.25, y: body.midY))
        case 4: // 四角
            p.addRoundedRect(in: body, cornerSize: CGSize(width: 4, height: 4))
        case 5: // 低い丸
            p.addEllipse(in: body.insetBy(dx: -2, dy: body.height * 0.08))
        default: // 丸
            p.addRoundedRect(in: body, cornerSize: CGSize(width: body.width * 0.42, height: body.width * 0.42))
        }
        return p
    }
}

struct FlaskView: View {
    let notes: [Note]
    var order: [Int] = []
    var style = 0
    var glow = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let capH = h * 0.16
            let bodyRect = CGRect(x: 0, y: capH, width: w, height: h - capH)
            let neckH = bodyRect.height * 0.18
            let fillH = (bodyRect.height - neckH) * 0.86
            ZStack(alignment: .top) {
                // 中身（下から）
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ForEach(Array(notes.enumerated().reversed()), id: \.offset) { _, n in
                        Rectangle().fill(Theme.scent(n.scent))
                            .overlay(n.cloudy > 0 ? Color.gray.opacity(0.35) : Color.clear)
                            .frame(height: fillH / 3)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .frame(width: w, height: bodyRect.height)
                .clipShape(FlaskShape(style: style))
                .offset(y: capH)
                FlaskShape(style: style).fill(Color.white.opacity(notes.isEmpty ? 0.6 : 0.18))
                    .frame(width: w, height: bodyRect.height).offset(y: capH)
                FlaskShape(style: style).stroke(Theme.glass, lineWidth: 1.2)
                    .frame(width: w, height: bodyRect.height).offset(y: capH)
                // 注文の目印（右の小さな点：下から ラスト・ミドル・トップ）
                if !order.isEmpty {
                    VStack(spacing: 3) {
                        ForEach(Array(order.enumerated().reversed()), id: \.offset) { i, s in
                            Circle().fill(Theme.scent(s)).frame(width: 7, height: 7)
                                .overlay(Circle().stroke(i < notes.count ? Theme.goldDeep : Theme.glass, lineWidth: 1))
                        }
                    }
                    .offset(x: w / 2 + 8, y: capH + bodyRect.height * 0.45)
                }
                // 金のふた
                RoundedRectangle(cornerRadius: 3)
                    .fill(LinearGradient(colors: [Theme.gold, Theme.goldDeep, Theme.gold], startPoint: .leading, endPoint: .trailing))
                    .frame(width: w * 0.44, height: capH)
                    .offset(y: glow ? 0 : -capH * 0.9)
                    .opacity(glow ? 1 : 0.55)
                    .shadow(color: Theme.gold.opacity(glow ? 0.6 : 0), radius: 8)
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.6), value: glow)
            .animation(.easeOut(duration: 0.4), value: notes)
        }
    }
}

/// 香りの小さな見本（丸いしずく）
struct ScentDot: View {
    let scent: Int
    var size: CGFloat = 14
    var body: some View {
        Circle().fill(Theme.scent(scent))
            .overlay(Circle().stroke(Theme.ink.opacity(0.25), lineWidth: 0.6))
            .overlay(Circle().fill(.white.opacity(0.6)).frame(width: size * 0.28).offset(x: -size * 0.18, y: -size * 0.18))
            .frame(width: size, height: size)
    }
}
