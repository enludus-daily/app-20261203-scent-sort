import SwiftUI

/// 明るい調香室：白い作業台、窓からのやわらかな光、光を通すガラス、乳白とパステルの層、金のふた。
/// 文字は細いセリフ。小さい文字は濃いすみれ色（明るい地に薄い灰色を置かない）
enum Theme {
    static let paper = Color(red: 0.984, green: 0.972, blue: 0.953)
    static let marble = Color(red: 0.957, green: 0.941, blue: 0.918)
    static let vein = Color(red: 0.86, green: 0.83, blue: 0.80)
    static let window = Color(red: 1.0, green: 0.965, blue: 0.89)
    static let ink = Color(red: 0.23, green: 0.19, blue: 0.25)
    /// 小さい文字にも使える濃さ（白い地で 6:1 以上）
    static let inkSoft = Color(red: 0.38, green: 0.33, blue: 0.40)
    static let gold = Color(red: 0.69, green: 0.55, blue: 0.34)
    static let goldDeep = Color(red: 0.52, green: 0.39, blue: 0.20)
    static let glass = Color(red: 0.66, green: 0.62, blue: 0.70)
    static let blush = Color(red: 0.98, green: 0.92, blue: 0.92)
    static let mist = Color(red: 0.93, green: 0.92, blue: 0.96)
    static let warn = Color(red: 0.62, green: 0.25, blue: 0.30)

    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 14
    static let radiusL: CGFloat = 26
    static let hairline: CGFloat = 0.75

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .light) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
    static func label(_ size: CGFloat = 13, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func scent(_ id: Int) -> Color {
        let c = Catalog.scent(id).rgb
        return Color(red: c.0, green: c.1, blue: c.2)
    }
}

/// 伝票の形（角が内側に欠けた札）
struct TicketShape: Shape {
    var notch: CGFloat = 10
    func path(in r: CGRect) -> Path {
        var p = Path()
        let n = notch
        p.move(to: CGPoint(x: r.minX + n, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - n, y: r.minY))
        p.addArc(center: CGPoint(x: r.maxX, y: r.minY), radius: n, startAngle: .degrees(180), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - n))
        p.addArc(center: CGPoint(x: r.maxX, y: r.maxY), radius: n, startAngle: .degrees(270), endAngle: .degrees(180), clockwise: true)
        p.addLine(to: CGPoint(x: r.minX + n, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX, y: r.maxY), radius: n, startAngle: .degrees(0), endAngle: .degrees(270), clockwise: true)
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + n))
        p.addArc(center: CGPoint(x: r.minX, y: r.minY), radius: n, startAngle: .degrees(90), endAngle: .degrees(0), clockwise: true)
        p.closeSubpath()
        return p
    }
}

/// 伝票の地（白い紙ではなく、うすいすりガラス＋金の細線）
struct TicketBackground: View {
    var tint: Color = Theme.paper
    var body: some View {
        TicketShape()
            .fill(tint.opacity(0.92))
            .overlay(TicketShape().inset(by: 3.5).stroke(Theme.gold.opacity(0.55), style: StrokeStyle(lineWidth: Theme.hairline, dash: [2, 2.5])))
            .overlay(TicketShape().stroke(Theme.gold.opacity(0.8), lineWidth: Theme.hairline))
    }
}

extension TicketShape: InsettableShape {
    func inset(by amount: CGFloat) -> some InsettableShape { InsetTicket(base: self, amount: amount) }
}

struct InsetTicket: InsettableShape {
    var base: TicketShape
    var amount: CGFloat
    func path(in rect: CGRect) -> Path { base.path(in: rect.insetBy(dx: amount, dy: amount)) }
    func inset(by more: CGFloat) -> some InsettableShape { InsetTicket(base: base, amount: amount + more) }
}

/// 主なボタン：濃いすみれ色の地に、紙の色の文字（グラデーションは使わない）
struct InkButtonStyle: ButtonStyle {
    var filled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.serif(17, .regular))
            .foregroundStyle(filled ? Theme.paper : Theme.ink)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                Capsule().fill(filled ? Theme.ink : Theme.paper.opacity(0.9))
            )
            .overlay(Capsule().stroke(filled ? Theme.gold.opacity(0.9) : Theme.ink.opacity(0.55), lineWidth: Theme.hairline))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 作業台の道具のボタン（下に固定）
struct ToolButtonStyle: ButtonStyle {
    var enabled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(12, .semibold))
            .foregroundStyle(enabled ? Theme.ink : Theme.inkSoft)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper.opacity(configuration.isPressed ? 0.7 : 0.95)))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.gold.opacity(0.7), lineWidth: Theme.hairline))
            .opacity(enabled ? 1 : 0.6)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 小さな見出し（金の細線と字間）
struct Eyebrow: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Theme.gold).frame(width: 14, height: Theme.hairline)
            Text(Lang.isJapanese ? text : text.uppercased()).font(Theme.label(11, .semibold)).tracking(1.6).foregroundStyle(Theme.goldDeep)
        }
    }
}
