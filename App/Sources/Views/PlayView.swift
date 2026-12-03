import SwiftUI

/// 作業台：上に注文の伝票と香水瓶、真ん中に小瓶、下に道具（固定）。
/// Duo の内側など広い画面（size class regular）は、左に作業台、右に伝票と香りの図鑑
struct PlayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var hSize

    var body: some View {
        ZStack {
            StudioBackground(tableTop: hSize == .regular ? 0.2 : 0.33)
            if hSize == .regular {
                HStack(alignment: .top, spacing: 20) {
                    VStack(spacing: 10) {
                        TopBar()
                        BannerLine()
                        VialGrid()
                        ToolBar()
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 14) {
                        OrderTicket(showFlask: true)
                        ScentGuide()
                    }
                    .frame(width: 330)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 8) {
                    TopBar()
                    OrderTicket(showFlask: true)
                    BannerLine()
                    VialGrid()
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .safeAreaInset(edge: .bottom) {
                    ToolBar().padding(.horizontal, 16).padding(.bottom, 6)
                }
            }
        }
    }
}

private struct TopBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            Button { model.quit() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.paper.opacity(0.9)))
                    .overlay(Circle().stroke(Theme.gold.opacity(0.6), lineWidth: Theme.hairline))
            }
            .accessibilityLabel(tr("作業台を出る", "Leave the bench"))
            .accessibilityIdentifier("main.quit")
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.label(11, .semibold)).tracking(1.2).foregroundStyle(Theme.goldDeep)
                CustomerDots()
            }
            Spacer()
            MovesMeter()
        }
    }

    private var title: String {
        switch model.session {
        case .daily(_, let i): trf("今日のお客 %d / %d", "Today's guest %d of %d", i + 1, DayPlan.customersPerDay)
        case .past(let d, let i): trf("%@ のお客 %d / %d", "%@ · guest %d of %d", d, i + 1, DayPlan.customersPerDay)
        case .practice: tr("練習", "Practice")
        }
    }
}

/// 今日のお客 5 人の進み
private struct CustomerDots: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 5) {
            switch model.session {
            case .daily(let day, let idx), .past(let day, let idx):
                let scores = model.save.days[day]?.scores ?? []
                ForEach(0..<DayPlan.customersPerDay, id: \.self) { i in
                    Circle()
                        .fill(i < scores.count ? (scores[i] > 0 ? Theme.gold : Theme.warn.opacity(0.5)) : (i == idx ? Theme.ink : Theme.paper))
                        .overlay(Circle().stroke(Theme.ink.opacity(0.4), lineWidth: 0.6))
                        .frame(width: 8, height: 8)
                }
            case .practice:
                Text(trf("仕上げた香水 %d", "%d perfumes made", model.save.perfumesTotal))
                    .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
            }
        }
    }
}

/// 手数と、お客の待てる手数
private struct MovesMeter: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(model.moves)").font(Theme.serif(24, .regular)).monospacedDigit().foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text(model.isCalm ? tr("手", "moves") : trf("/ %d 手", "/ %d moves", model.patience))
                    .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
            }
            if !model.isCalm {
                let left = Double(model.movesLeft) / Double(max(1, model.patience))
                Capsule().fill(Theme.glass.opacity(0.25)).frame(width: 92, height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(left < 0.25 ? Theme.warn : Theme.gold).frame(width: 92 * left, height: 4)
                    }
                    .accessibilityLabel(trf("お客が待てるのはあと %d 手", "The customer will wait %d more moves", model.movesLeft))
            }
        }
        .animation(.easeOut(duration: 0.25), value: model.moves)
    }
}

/// 注文の伝票＋香水瓶
struct OrderTicket: View {
    @Environment(AppModel.self) private var model
    var showFlask = true

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Monogram(regular: model.customer.regular, size: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(model.regular.name).font(Theme.serif(17, .regular)).foregroundStyle(Theme.ink)
                        Text(model.regular.role).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                    }
                }
                Text(verbatim: Lang.isJapanese ? "「" + model.regular.ask + "」" : "“" + model.regular.ask + "”")
                    .font(Theme.serif(13)).foregroundStyle(Theme.ink)
                    .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                // 上から トップ・ミドル・ラスト
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(model.board.order.enumerated().reversed()), id: \.offset) { i, s in
                        NoteRow(role: i, scent: s, done: model.board.flask.count > i, next: model.board.flask.count == i)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showFlask {
                Button { model.tapFlask() } label: {
                    FlaskView(notes: model.board.flask, order: model.board.order, style: model.flaskStyle, glow: model.board.finished)
                        .frame(width: 62, height: 104)
                        .padding(.trailing, 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("香水瓶", "Perfume bottle"))
                .accessibilityIdentifier("main.flask")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(TicketBackground())
    }
}

private struct NoteRow: View {
    let role: Int
    let scent: Int
    let done: Bool
    let next: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(roleName).font(Theme.label(10, .semibold)).tracking(0.8).foregroundStyle(Theme.goldDeep)
                .frame(width: 44, alignment: .leading)
            ScentDot(scent: scent, size: 12)
            Text(Catalog.scent(scent).name).font(Theme.label(13, next ? .semibold : .regular)).foregroundStyle(Theme.ink)
                .strikethrough(done, color: Theme.goldDeep)
            if done {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.goldDeep)
            } else if next {
                Text(tr("← 次", "← next")).font(Theme.label(10, .semibold)).foregroundStyle(Theme.warn)
            }
        }
    }

    private var roleName: String {
        switch role {
        case 0: tr("ラスト", "BASE")
        case 1: tr("ミドル", "HEART")
        default: tr("トップ", "TOP")
        }
    }
}

/// 常連の頭文字のしるし
struct Monogram: View {
    let regular: Int
    var size: CGFloat = 30
    var body: some View {
        let fam = (regular * 3) % Catalog.families.count
        let c = Catalog.families[fam].rgb
        Text(String(Catalog.regulars[regular].en.prefix(1)))
            .font(Theme.serif(size * 0.5, .regular))
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(Color(red: c.0, green: c.1, blue: c.2).opacity(0.45)))
            .overlay(Circle().stroke(Theme.gold, lineWidth: Theme.hairline))
    }
}

/// 一言（固定の高さ。並びが動かないように）
private struct BannerLine: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Text(model.banner ?? hintText)
            .font(Theme.label(13, .medium))
            .foregroundStyle(model.banner == nil ? Theme.inkSoft : Theme.ink)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 36)
            .animation(.easeOut(duration: 0.2), value: model.banner)
    }

    private var hintText: String {
        if model.selected != nil { return tr("注ぐ先の瓶をタップ", "Tap where to pour") }
        return tr("下から ラスト → ミドル → トップ の順に重ねます", "Layer from the bottom: base → heart → top")
    }
}

/// 小瓶の並び（多いときは 2 段）。瓶は 56pt 以上の幅
struct VialGrid: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var hSize

    var body: some View {
        GeometryReader { geo in
            let n = model.board.vials.count
            let rows = n <= 4 ? 1 : 2
            let perRow = Int((Double(n) / Double(rows)).rounded(.up))
            let gap: CGFloat = 12
            let vw = min(hSize == .regular ? 118 : 84, (geo.size.width - CGFloat(perRow - 1) * gap) / CGFloat(perRow))
            let rowH = geo.size.height / CGFloat(rows)
            let vh = min(vw * 2.9, rowH - 34)
            VStack(spacing: 0) {
                ForEach(0..<rows, id: \.self) { r in
                    HStack(alignment: .bottom, spacing: gap) {
                        ForEach(r * perRow..<min(n, (r + 1) * perRow), id: \.self) { i in
                            VialButton(index: i, width: vw, height: vh)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: hSize == .regular ? .center : .bottom)
                    .padding(.bottom, 12)
                }
            }
        }
    }
}

private struct VialButton: View {
    @Environment(AppModel.self) private var model
    let index: Int
    let width: CGFloat
    let height: CGFloat
    @State private var shaking = false

    var body: some View {
        let board = model.board
        let pour = model.pour
        Button { model.tapVial(index) } label: {
            VialView(layers: board.vials[index],
                     selected: model.selected == index,
                     pure: board.isPure(index),
                     shaking: shaking,
                     pouringIn: pour?.to == index ? pour?.scent : nil)
                .frame(width: width, height: height)
                .rotationEffect(.degrees(pour?.from == index && pour?.to != index ? (((pour?.to ?? 0) > index || pour?.to == -1) ? 14 : -14) : 0), anchor: .bottom)
                .animation(.easeInOut(duration: 0.2), value: pour?.id)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label(board))
        .accessibilityIdentifier("main.vial.\(index)")
        .onChange(of: model.shake) { _, v in
            guard v == index else { return }
            shaking = true
            Task {
                try? await Task.sleep(for: .milliseconds(160))
                shaking = false
                if model.shake == index { model.shake = nil }
            }
        }
    }

    private func label(_ b: Board) -> String {
        let v = b.vials[index]
        if v.isEmpty { return trf("空き瓶 %d", "Empty vial %d", index + 1) }
        let names = v.reversed().map { Catalog.scent($0.scent).name }.joined(separator: ", ")
        return trf("瓶 %d：上から %@", "Vial %d, top down: %@", index + 1, names)
    }
}

/// 下に固定の道具：1 手戻る・やり直す・ヒント・蒸留・香水瓶へ
struct ToolBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 8) {
            tool(tr("戻る", "Undo"), "arrow.uturn.backward", badge: model.isCalm ? nil : model.undosLeft, enabled: !model.history.isEmpty, id: "main.undo") { model.undo() }
            tool(tr("やり直す", "Restart"), "arrow.counterclockwise", badge: nil, enabled: true, id: "main.reset") { model.reset() }
            tool(tr("ヒント", "Hint"), "lightbulb", badge: model.hintsLeft > 9 ? nil : model.hintsLeft, enabled: model.hintsLeft > 0, id: "main.hint") { model.hint() }
            tool(tr("蒸留", "Distill"), "drop.degreesign", badge: model.distillsLeft > 9 ? nil : model.distillsLeft, enabled: model.distillsLeft > 0, id: "main.distill") { model.distill() }
            tool(tr("香水瓶へ", "Add"), "arrow.down.to.line", badge: nil, enabled: model.selected.map { model.board.canDrop($0) } ?? false, id: "main.add") { model.tapFlask() }
        }
    }

    private func tool(_ title: String, _ icon: String, badge: Int?, enabled: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 17, weight: .regular))
                Text(title).lineLimit(1).minimumScaleFactor(0.7)
            }
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text("\(badge)").font(Theme.label(9, .bold)).foregroundStyle(Theme.paper)
                        .frame(minWidth: 15, minHeight: 15)
                        .background(Circle().fill(Theme.goldDeep))
                        .offset(x: 14, y: -6)
                }
            }
        }
        .buttonStyle(ToolButtonStyle(enabled: enabled))
        .frame(minWidth: 56)
        .accessibilityIdentifier(id)
    }
}

/// 広い画面の右：この注文の香りの図鑑
private struct ScentGuide: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: tr("作業台の香り", "ON THE BENCH"))
            let scents = Array(Set(model.board.vials.flatMap { $0.map(\.scent) } + model.board.flask.map(\.scent))).sorted()
            ForEach(scents, id: \.self) { s in
                HStack(alignment: .top, spacing: 10) {
                    ScentDot(scent: s, size: 16)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Catalog.scent(s).name).font(Theme.serif(15, .regular)).foregroundStyle(Theme.ink)
                        Text(Catalog.scent(s).note).font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(TicketBackground())
    }
}
