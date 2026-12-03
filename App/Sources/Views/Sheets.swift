import StoreKit
import SwiftUI

struct SheetContent: View {
    let sheet: SheetKind
    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            switch sheet {
            case .result: ResultSheet()
            case .book: BookSheet()
            case .days: DaysSheet()
            case .settings: SettingsSheet()
            case .paywall: PaywallSheet()
            case .howto: HowtoSheet()
            }
        }
    }
}

/// シートの見出しと閉じる
private struct SheetHeader: View {
    @Environment(AppModel.self) private var model
    let eyebrow: String
    let title: String
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: eyebrow)
                Text(title).font(Theme.serif(26)).foregroundStyle(Theme.ink)
            }
            Spacer()
            Button { model.activeSheet = nil } label: {
                Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .overlay(Circle().stroke(Theme.gold.opacity(0.6), lineWidth: Theme.hairline))
            }
            .accessibilityLabel(tr("閉じる", "Close"))
            .accessibilityIdentifier("main.close")
        }
    }
}

// MARK: - 結果

struct ResultSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let s = model.summary {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 18) {
                        if s.left { left(s) } else { made(s) }
                    }
                    .padding(24)
                }
                .scrollBounceBehavior(.basedOnSize)
                buttons(s)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
            }
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private func made(_ s: Summary) -> some View {
        let r = Catalog.regulars[s.regular]
        Eyebrow(text: s.dayDone ? tr("今日の 5 本がそろいました", "ALL FIVE DONE TODAY") : tr("仕上がりました", "FINISHED"))
        FlaskView(notes: s.order.map { Note(scent: $0, cloudy: 0) }, style: model.flaskStyle, glow: true)
            .frame(width: 96, height: 160)
            .padding(.top, 4)
        Text(s.name).font(Theme.serif(26)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
        Stars(n: Scoring.stars(s.score), size: 20)
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("\(s.score)").font(Theme.serif(44, .regular)).foregroundStyle(Theme.goldDeep).monospacedDigit()
            Text(tr("点", "pts")).font(Theme.label(13)).foregroundStyle(Theme.inkSoft)
        }
        VStack(alignment: .leading, spacing: 6) {
            line(trf("手数 %d（最短 %d）", "%d moves (best %d)", s.moves, s.par), ok: s.moves <= s.par)
            line(s.inOrder ? tr("順番どおり：ラスト → ミドル → トップ", "In order: base → heart → top") : tr("順番違い：点が 4 割下がりました", "Out of order: −40%"), ok: s.inOrder)
            if s.cloudy > 0 { line(trf("濁った香り %d つ", "%d cloudy notes", s.cloudy), ok: false) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(TicketBackground())
        // お客の一言と話
        HStack(alignment: .top, spacing: 10) {
            Monogram(regular: s.regular, size: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(r.name).font(Theme.serif(15, .regular)).foregroundStyle(Theme.ink)
                if let i = s.newStory {
                    if i == 0 || model.isPro {
                        Text(r.story(i)).font(Theme.serif(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        Text(tr("新しい話が図鑑に入りました", "A new story was added to the atlas")).font(Theme.label(11, .semibold)).foregroundStyle(Theme.goldDeep)
                    } else {
                        Text(tr("話の続きは Pro で読めます。", "The rest of the story is in Pro.")).font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                    }
                } else {
                    Text(Scoring.stars(s.score) == 3 ? tr("まさにこれ！ ありがとう。", "This is exactly it. Thank you!") : tr("いい香り。また来ますね。", "Lovely. I'll be back."))
                        .font(Theme.serif(14)).foregroundStyle(Theme.ink)
                }
            }
            Spacer(minLength: 0)
        }
        if s.dayDone {
            Text(trf("続けて %d 日。明日は新しい 5 人が来ます。", "%d-day streak. Five new guests tomorrow.", s.streak))
                .font(Theme.label(13, .semibold)).foregroundStyle(Theme.goldDeep)
        }
        ShareLink(item: shareText(s)) {
            Label(tr("この香水を共有", "Share this perfume"), systemImage: "square.and.arrow.up")
                .font(Theme.label(13, .semibold)).foregroundStyle(Theme.goldDeep)
        }
    }

    @ViewBuilder
    private func left(_ s: Summary) -> some View {
        let r = Catalog.regulars[s.regular]
        Eyebrow(text: tr("お客が帰ってしまいました", "THE GUEST LEFT"))
        Monogram(regular: s.regular, size: 72).opacity(0.7).padding(.top, 8)
        Text(trf("%@ は待ちきれませんでした", "%@ couldn't wait any longer", r.name))
            .font(Theme.serif(22)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
        Text(trf("待てるのは %d 手まで。最短は %d 手です。空き瓶を先に使うと手数が減ります。", "They wait up to %d moves; the best is %d. Using empty vials early saves moves.", Scoring.patience(par: s.par), s.par))
            .font(Theme.label(14)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
    }

    /// 共有の文（香りの名前と点。ネタばれになる並びは書かない）
    private func shareText(_ s: Summary) -> String {
        let notes = s.order.reversed().map { Catalog.scent($0).name }.joined(separator: " / ")
        let stars = String(repeating: "★", count: Scoring.stars(s.score)) + String(repeating: "☆", count: 3 - Scoring.stars(s.score))
        return trf("「%@」%@ %d 点（%d 手）\n%@\n#ひかりの調香室", "\"%@\" %@ %d pts (%d moves)\n%@\n#PerfumePour", s.name, stars, s.score, s.moves, notes)
    }

    private func line(_ text: String, ok: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: ok ? "checkmark.circle" : "minus.circle").foregroundStyle(ok ? Theme.goldDeep : Theme.warn)
            Text(text).font(Theme.label(14)).foregroundStyle(Theme.ink)
        }
    }

    @ViewBuilder
    private func buttons(_ s: Summary) -> some View {
        VStack(spacing: 10) {
            if s.left {
                Button { model.reset() } label: { Text(tr("もう一度（−10 点）", "Try again (−10)")) }
                    .buttonStyle(InkButtonStyle())
                    .accessibilityIdentifier("main.retry")
                Button { model.letGo() } label: { Text(tr("見送って次へ", "Let them go")) }
                    .buttonStyle(InkButtonStyle(filled: false))
                    .accessibilityIdentifier("main.letGo")
            } else {
                Button { model.next() } label: {
                    Text(nextTitle(s))
                }
                .buttonStyle(InkButtonStyle())
                .accessibilityIdentifier("main.next")
                if !s.dayDone, case .daily = s.kind {
                    Button {
                        model.activeSheet = nil
                        model.summary = nil
                        model.screen = .home
                    } label: { Text(tr("ホームへ", "Home")) }
                    .buttonStyle(InkButtonStyle(filled: false))
                    .accessibilityIdentifier("main.home")
                }
            }
        }
    }

    private func nextTitle(_ s: Summary) -> String {
        switch s.kind {
        case .practice: tr("次の練習", "Next practice")
        default: s.dayDone ? tr("棚を見に戻る", "Back to the shelf") : tr("次のお客を迎える", "Welcome the next guest")
        }
    }
}

// MARK: - 図鑑

struct BookSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader(eyebrow: tr("図鑑", "Atlas"), title: tr("香りと常連", "Scents & regulars"))
            Picker("", selection: $model.bookTab) {
                Text(tr("香り", "Scents")).tag(0)
                Text(tr("常連", "Regulars")).tag(1)
            }
            .pickerStyle(.segmented)
            ScrollView {
                if model.bookTab == 0 { scents } else { regulars }
            }
        }
        .padding(20)
    }

    private var scents: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(Catalog.families.indices, id: \.self) { f in
                VStack(alignment: .leading, spacing: 8) {
                    Text(Lang.isJapanese ? Catalog.families[f].ja : Catalog.families[f].en)
                        .font(Theme.label(12, .semibold)).tracking(1).foregroundStyle(Theme.goldDeep)
                    ForEach(0..<6, id: \.self) { v in
                        row(Catalog.scent(f * 6 + v))
                    }
                }
            }
        }
    }

    private func row(_ s: Scent) -> some View {
        let m = model.save.mastery(s.id)
        let locked = !s.isFree && !model.isPro
        return HStack(alignment: .top, spacing: 10) {
            ScentDot(scent: s.id, size: 18).opacity(m == 0 ? 0.35 : 1)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(m == 0 && locked ? tr("？？？（Pro）", "??? (Pro)") : s.name)
                        .font(Theme.serif(16, .regular)).foregroundStyle(Theme.ink)
                    Spacer()
                    Stars(n: m, size: 9)
                }
                Text(m > 0 ? s.note : (locked ? tr("Pro の練習と過去の日に出てきます。", "Appears in Pro practice and past days.") : tr("まだ使っていない香り。", "Not used yet.")))
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }

    private var regulars: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(Catalog.regulars) { r in
                let open = model.save.storiesOpen(r.id)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Monogram(regular: r.id, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(r.name).font(Theme.serif(16, .regular)).foregroundStyle(Theme.ink)
                            Text(trf("%@・来た回数 %d", "%@ · %d visits", r.role, model.save.visits[r.id] ?? 0)).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                        }
                    }
                    ForEach(0..<3, id: \.self) { i in
                        if i < open && (i == 0 || model.isPro) {
                            Text("— " + r.story(i)).font(Theme.serif(14)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text(i < open ? tr("— 続きは Pro で", "— Continue in Pro") : trf("— %d 回来ると開きます", "— Opens after %d visits", Regular.storyVisits[i]))
                                .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                        }
                    }
                }
                .padding(12)
                .background(TicketBackground())
            }
        }
    }
}

// MARK: - 過去の日

struct DaysSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader(eyebrow: tr("過去の日", "Past days"), title: tr("30 日の注文", "30 days of orders"))
            if !model.isPro {
                Button { model.activeSheet = .paywall } label: {
                    Text(tr("Pro で、過去 30 日の注文を受けられます", "With Pro, take orders from the last 30 days"))
                        .font(Theme.label(13, .semibold)).foregroundStyle(Theme.goldDeep)
                        .frame(maxWidth: .infinity).padding(12)
                        .overlay(RoundedRectangle(cornerRadius: Theme.radiusM).stroke(Theme.gold, lineWidth: Theme.hairline))
                }
                .accessibilityIdentifier("main.daysPro")
            }
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(1...30, id: \.self) { back in
                        let day = Days.offset(model.now, days: -back, calendar: model.calendar)
                        let rec = model.save.days[day]
                        Button {
                            model.activeSheet = nil
                            model.startPast(day)
                        } label: {
                            HStack {
                                Text(day).font(Theme.serif(15, .regular)).foregroundStyle(Theme.ink).monospacedDigit()
                                Spacer()
                                if let rec, rec.served > 0 {
                                    Text(trf("%d 人・%d 点", "%d guests · %d pts", rec.served, rec.total)).font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                                    Stars(n: min(3, rec.stars / 5), size: 8)
                                } else {
                                    Text(tr("まだ", "Not played")).font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                                }
                                Image(systemName: model.isPro ? "chevron.right" : "lock").font(.system(size: 12)).foregroundStyle(Theme.goldDeep)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: Theme.radiusM).fill(Theme.marble))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(20)
    }
}

// MARK: - 設定

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader(eyebrow: tr("設定", "Settings"), title: tr("作業台の設定", "Bench settings"))
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Toggle(tr("音", "Sound"), isOn: $model.soundOn)
                    Toggle(tr("振動", "Haptics"), isOn: $model.hapticsOn)
                    Toggle(tr("のんびり（手数を数えない・Pro）", "Relaxed: no move limit (Pro)"), isOn: Binding(
                        get: { model.calm },
                        set: { v in if model.isPro { model.calm = v } else { model.activeSheet = .paywall } }))
                    VStack(alignment: .leading, spacing: 8) {
                        Text(tr("香水瓶の形（Pro は 6 種）", "Bottle shape (6 in Pro)")).font(Theme.label(14, .medium)).foregroundStyle(Theme.ink)
                        HStack(spacing: 10) {
                            ForEach(0..<6, id: \.self) { i in
                                Button {
                                    if i == 0 || model.isPro { model.flaskStyle = i } else { model.activeSheet = .paywall }
                                } label: {
                                    FlaskView(notes: [Note(scent: 24, cloudy: 0), Note(scent: 6, cloudy: 0), Note(scent: 0, cloudy: 0)], style: i, glow: true)
                                        .frame(width: 34, height: 58)
                                        .padding(6)
                                        .background(RoundedRectangle(cornerRadius: Theme.radiusS).stroke(model.flaskStyle == i ? Theme.goldDeep : Theme.gold.opacity(0.3), lineWidth: model.flaskStyle == i ? 1.5 : Theme.hairline))
                                        .opacity(i == 0 || model.isPro ? 1 : 0.5)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Button { model.activeSheet = .howto } label: {
                        Label(tr("遊び方", "How to play"), systemImage: "questionmark.circle")
                    }
                    .foregroundStyle(Theme.ink)
                    Divider()
                    if model.isPro {
                        Label(tr("Pro を使っています。ありがとうございます。", "You have Pro. Thank you!"), systemImage: "checkmark.seal")
                            .foregroundStyle(Theme.goldDeep)
                    } else {
                        Button { model.activeSheet = .paywall } label: { Text(tr("Pro を見る", "See Pro")) }
                            .buttonStyle(InkButtonStyle())
                            .accessibilityIdentifier("main.seePro")
                    }
                    Button { Task { await model.restore() } } label: { Text(tr("購入を復元", "Restore purchases")) }
                        .foregroundStyle(Theme.goldDeep)
                    Text(tr("記録は端末の中だけに保存します。集めるデータはありません。", "Your records stay on this device. No data is collected."))
                        .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                }
                .tint(Theme.goldDeep)
                .font(Theme.label(15))
                .foregroundStyle(Theme.ink)
            }
        }
        .padding(20)
    }
}

// MARK: - Pro

struct PaywallSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SheetHeader(eyebrow: "PRO", title: tr("調香室を広げる", "Expand your studio"))
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(0..<6, id: \.self) { i in
                            FlaskView(notes: [Note(scent: [24, 30, 27, 33, 26, 31][i], cloudy: 0), Note(scent: [6, 12, 9, 15, 10, 17][i], cloudy: 0), Note(scent: [0, 18, 3, 21, 4, 23][i], cloudy: 0)], style: i, glow: true)
                                .frame(width: 40, height: 68)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 8)
                    feature("drop", tr("香り 24 → 48", "24 → 48 scents"), tr("ライム・椿・藤・ヒノキ・ハチミツ・睡蓮…。練習と過去の日に出てきます。", "Lime, camellia, wisteria, hinoki, honey, water lily… in practice and past days."))
                    feature("text.book.closed", tr("常連 12 人の話の続き", "Every regular's full story"), tr("来るたびに開く 2 つめ・3 つめの話（24 話）。", "The 2nd and 3rd chapters that open as they visit (24 stories)."))
                    feature("calendar", tr("過去 30 日の注文", "The last 30 days"), tr("見のがした日の 5 人を、あとから迎えられます。", "Welcome guests from days you missed."))
                    feature("sparkles", tr("香水瓶の形 6 種", "6 bottle shapes"), tr("切子・しずく・背の高い瓶…。棚と仕上げの瓶が変わります。", "Faceted, teardrop, tall… changes your shelf and finished bottles."))
                    feature("leaf", tr("のんびり", "Relaxed mode"), tr("手数を数えず、戻るも無限。ゆっくり香りを重ねたい日に。", "No move limit and unlimited undo, for slow evenings."))
                    Text(tr("毎日の 5 人・練習・図鑑の 24 の香りは、ずっと無料です。広告はありません。", "Daily guests, practice and the 24-scent atlas are free forever. No ads."))
                        .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                }
                .padding(20)
            }
            VStack(spacing: 10) {
                Button { Task { await model.buyPro() } } label: {
                    Text(buyTitle)
                }
                .buttonStyle(InkButtonStyle())
                .disabled(product == nil)
                .accessibilityIdentifier("main.buy")
                Button { Task { await model.restore() } } label: {
                    Text(tr("購入を復元", "Restore purchases")).font(Theme.label(13, .semibold)).foregroundStyle(Theme.goldDeep)
                }
                .accessibilityIdentifier("main.restore")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    private var product: Product? { model.purchases.products.first { $0.id == AppModel.proID } }

    private var buyTitle: String {
        if model.isPro { return tr("Pro を使っています", "You have Pro") }
        if let p = product { return trf("一度だけ %@ で Pro にする", "Get Pro once for %@", p.displayPrice) }
        return model.purchases.loadState == .loading ? tr("読み込み中…", "Loading…") : tr("いまは購入できません", "Not available right now")
    }

    private func feature(_ icon: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 18)).foregroundStyle(Theme.goldDeep).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.serif(17, .regular)).foregroundStyle(Theme.ink)
                Text(body).font(Theme.label(13)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - 遊び方

struct HowtoSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader(eyebrow: tr("遊び方", "How to play"), title: tr("香りを重ねる", "Layering scents"))
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    step("1", tr("瓶をタップ → 別の瓶をタップで、上の層を注ぎます。同じ香りの上か、空き瓶にだけ注げます。", "Tap a vial, then another to pour its top layers. Pour only onto the same scent or into an empty vial."))
                    step("2", tr("4 層とも同じ香りになった瓶は、香水瓶に入れられます。入れると瓶が空きます。", "A vial with 4 layers of one scent can go into the perfume bottle, which frees the vial."))
                    step("3", tr("注文は下から ラスト → ミドル → トップ の順。順番が違うと点が 4 割下がります。", "Orders go from the bottom: base → heart → top. Out of order costs 40%."))
                    step("4", tr("お客が待てる手数には限りがあります。空き瓶を先に使うと少ない手数で仕上がります。", "Guests only wait so many moves. Plan with the empty vials to finish in fewer moves."))
                    step("5", tr("違う香りの上に注ぐと「混ぜる」になります（1 日 2 回）。濁った香りは点が下がり、蒸留（1 日 1 回）で戻せます。", "Pouring onto a different scent mixes it (2 a day). Cloudy notes lose points; distill once a day to clear them."))
                }
                .font(Theme.label(15)).foregroundStyle(Theme.ink)
            }
        }
        .padding(20)
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(n).font(Theme.serif(20, .regular)).foregroundStyle(Theme.goldDeep).frame(width: 22)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}
