import SwiftUI

/// ホーム：今日のお客 5 人の伝票、今日の棚（仕上げた香水）、図鑑の進み。主なボタンは下に固定
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var hSize

    var body: some View {
        ZStack {
            StudioBackground(tableTop: hSize == .regular ? 0.3 : 0.4)
            if hSize == .regular {
                HStack(alignment: .top, spacing: 28) {
                    VStack(alignment: .leading, spacing: 18) {
                        Header()
                        GuestRow()
                        Spacer(minLength: 0)
                        Actions()
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 16) {
                        TodayShelf(big: true)
                        RegularTeaser()
                        Stats()
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(28)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Header()
                    GuestRow()
                    TodayShelf()
                    Stats()
                    RegularTeaser()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .frame(maxHeight: .infinity, alignment: .top)
                .safeAreaInset(edge: .bottom) {
                    Actions().padding(.horizontal, 16).padding(.bottom, 8)
                }
            }
        }
    }
}

private struct Header: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: model.now.formatted(.dateTime.month(.wide).day().weekday(.wide).locale(Lang.locale)).uppercased())
                Text(tr("ひかりの調香室", "Perfume Pour"))
                    .font(Theme.serif(32)).foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.7).lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(model.save.streak)").font(Theme.serif(30, .regular)).foregroundStyle(Theme.goldDeep).monospacedDigit()
                Text(tr("日つづけて", "day streak")).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
            }
        }
    }
}

/// 今日のお客 5 人
private struct GuestRow: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let list = model.customers(for: model.today)
        let rec = model.todayRecord
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tr("今日のお客", "Today's guests")).font(Theme.serif(17, .regular)).foregroundStyle(Theme.ink)
                Spacer()
                Text(trf("%d / %d 人", "%d of %d", rec.served, DayPlan.customersPerDay)).font(Theme.label(12, .semibold)).foregroundStyle(Theme.goldDeep)
            }
            HStack(spacing: 6) {
                ForEach(Array(list.enumerated()), id: \.offset) { i, c in
                    VStack(spacing: 5) {
                        Monogram(regular: c.regular, size: 34)
                            .opacity(i < rec.served ? 0.55 : 1)
                        Text(Catalog.regulars[c.regular].name).font(Theme.label(11, .medium)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                        if i < rec.served {
                            Stars(n: rec.scores[i] > 0 ? Scoring.stars(rec.scores[i]) : 0, size: 8)
                        } else {
                            HStack(spacing: 2) {
                                ForEach(c.scents.prefix(3), id: \.self) { s in Circle().fill(Theme.scent(s)).frame(width: 6, height: 6) }
                            }
                            .frame(height: 9)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(TicketBackground(tint: i == rec.served ? Theme.blush : Theme.paper))
                }
            }
        }
    }
}

struct Stars: View {
    let n: Int
    var size: CGFloat = 10
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < n ? "star.fill" : "star")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(i < n ? Theme.gold : Theme.inkSoft.opacity(0.7))
            }
        }
    }
}

/// 今日の棚：仕上げた香水が並ぶ
private struct TodayShelf: View {
    @Environment(AppModel.self) private var model
    var big = false
    var body: some View {
        let perfumes = model.todayRecord.perfumes
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: tr("今日の棚", "TODAY'S SHELF"))
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(0..<DayPlan.customersPerDay, id: \.self) { i in
                    if i < perfumes.count {
                        let p = perfumes[i]
                        FlaskView(notes: p.order.map { Note(scent: $0, cloudy: 0) }, style: model.flaskStyle, glow: true)
                            .frame(width: big ? 72 : 46, height: big ? 132 : 84)
                            .frame(maxWidth: .infinity)
                    } else {
                        FlaskView(notes: [], style: model.flaskStyle)
                            .frame(width: big ? 72 : 46, height: big ? 132 : 84)
                            .opacity(0.45)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.top, 6)
            Rectangle().fill(Theme.gold.opacity(0.5)).frame(height: 2)
            Text(model.todayRecord.done
                 ? trf("今日の 5 本がそろいました。合計 %d 点", "All 5 perfumes done today. %d points", model.todayRecord.total)
                 : tr("お客の注文どおりに香りを重ねると、ここに並びます。", "Perfumes you finish today line up here."))
                .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
        }
        .padding(14)
        .frame(maxHeight: big ? 420 : 260)
        .background(TicketBackground())
    }
}

private struct Stats: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 8) {
            stat("\(model.save.discovered)", tr("図鑑の香り", "Scents found"), sub: model.isPro ? "/ 48" : "/ 24")
            stat("\(model.save.perfumesTotal)", tr("仕上げた香水", "Perfumes"), sub: nil)
            stat("\(model.save.threeStarTotal)", tr("星 3 つ", "3-star"), sub: nil)
        }
    }

    private func stat(_ v: String, _ label: String, sub: String?) -> some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(v).font(Theme.serif(22, .regular)).foregroundStyle(Theme.ink).monospacedDigit()
                if let sub { Text(sub).font(Theme.label(11)).foregroundStyle(Theme.inkSoft) }
            }
            Text(label).font(Theme.label(11)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.gold.opacity(0.55), lineWidth: Theme.hairline))
    }
}

/// 次に来る常連の一言（話が開く楽しみ）
private struct RegularTeaser: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let list = model.customers(for: model.today)
        let rec = model.todayRecord
        let c = list[min(rec.served, list.count - 1)]
        let r = Catalog.regulars[c.regular]
        let open = model.save.storiesOpen(c.regular)
        HStack(alignment: .top, spacing: 10) {
            Monogram(regular: c.regular, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(rec.done ? tr("また明日、5 人が来ます", "Five more guests tomorrow") : trf("次は %@（%@）", "Next: %@, %@", r.name, r.role))
                    .font(Theme.serif(15, .regular)).foregroundStyle(Theme.ink)
                Text(open > 0 ? r.story(open - 1) : r.ask)
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(Theme.paper.opacity(0.85)))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).stroke(Theme.gold.opacity(0.5), lineWidth: Theme.hairline))
    }
}

private struct Actions: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(spacing: 10) {
            Button { model.startDaily() } label: {
                Text(model.todayRecord.done ? tr("練習の注文を受ける", "Take a practice order")
                     : (model.todayRecord.served == 0 ? tr("今日のお客を迎える", "Welcome today's guests")
                        : trf("続きから（%d 人目）", "Continue (guest %d)", model.todayRecord.served + 1)))
            }
            .buttonStyle(InkButtonStyle())
            .accessibilityIdentifier("main.daily")
            HStack(spacing: 8) {
                small(tr("練習", "Practice"), "flask", id: "main.practice") { model.startPractice() }
                small(tr("図鑑", "Atlas"), "book.closed", id: "main.book") { model.activeSheet = .book }
                small(tr("過去の日", "Past days"), "calendar", id: "main.days") { model.activeSheet = .days }
                small(tr("設定", "Settings"), "gearshape", id: "main.settings") { model.activeSheet = .settings }
            }
        }
    }

    private func small(_ title: String, _ icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            model.pressTick += 1
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 16))
                Text(title).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(ToolButtonStyle())
        .accessibilityIdentifier(id)
    }
}
