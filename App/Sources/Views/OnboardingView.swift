import SwiftUI

/// はじめの案内（3 ページ）。最初の 10 秒で「注いで、そろえて、順に重ねる」が分かるように、本物の瓶で見せる
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            StudioBackground(tableTop: 0.5)
            VStack(spacing: 18) {
                Spacer(minLength: 8)
                art
                    .frame(height: 260)
                VStack(spacing: 10) {
                    Eyebrow(text: "\(model.onboardingPage + 1) / 3")
                    Text(title).font(Theme.serif(28)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                    Text(text).font(Theme.label(15)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)
                Spacer(minLength: 8)
            }
            .safeAreaInset(edge: .bottom) {
                Group {
                    if model.onboardingPage < 2 {
                        Button {
                            model.pressTick += 1
                            withAnimation(.easeOut(duration: 0.25)) { model.onboardingPage += 1 }
                        } label: { Text(tr("つぎへ", "Next")) }
                        .accessibilityIdentifier("main.onboardNext")
                    } else {
                        Button {
                            model.pressTick += 1
                            model.onboarded = true
                        } label: { Text(tr("調香室をひらく", "Open the studio")) }
                        .accessibilityIdentifier("main.onboardStart")
                    }
                }
                .buttonStyle(InkButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 10)
            }
        }
    }

    private var title: String {
        switch model.onboardingPage {
        case 0: tr("香りを注ぎ分ける", "Pour the scents apart")
        case 1: tr("4 層そろえば、香水瓶へ", "Four of a kind goes in the bottle")
        default: tr("注文どおりに重ねる", "Layer it to order")
        }
    }

    private var text: String {
        switch model.onboardingPage {
        case 0: tr("混ざった小瓶から、同じ香りの上か空き瓶へ。上の層だけが動きます。", "From mixed vials, pour onto the same scent or into an empty vial. Only the top layers move.")
        case 1: tr("同じ香りが 4 層たまった瓶を、金のふたの香水瓶に入れます。瓶が空いて、次が楽になります。", "Send a vial of four matching layers into the gold-capped bottle. It frees the vial for your next move.")
        default: tr("お客の注文は 下から ラスト → ミドル → トップ。毎日 5 人の常連が来ます。少ない手数で仕上げるほど喜びます。", "Each order goes base → heart → top. Five regulars visit every day. Fewer moves, happier guests.")
        }
    }

    @ViewBuilder
    private var art: some View {
        let p = model.onboardingPage
        HStack(alignment: .bottom, spacing: 16) {
            switch p {
            case 0:
                VialView(layers: [24, 6, 0, 0].map { Layer(scent: $0) }, selected: true).frame(width: 62, height: 180)
                VialView(layers: [6, 6, 24].map { Layer(scent: $0) }).frame(width: 62, height: 180)
                VialView(layers: []).frame(width: 62, height: 180)
            case 1:
                VialView(layers: [24, 24, 24, 24].map { Layer(scent: $0) }, selected: true, pure: true).frame(width: 62, height: 180)
                FlaskView(notes: [], order: [24, 6, 0]).frame(width: 90, height: 150)
            default:
                FlaskView(notes: [Note(scent: 24, cloudy: 0), Note(scent: 6, cloudy: 0), Note(scent: 0, cloudy: 0)], order: [24, 6, 0], glow: true)
                    .frame(width: 110, height: 190)
                VStack(alignment: .leading, spacing: 8) {
                    note(tr("トップ", "TOP"), 0)
                    note(tr("ミドル", "HEART"), 6)
                    note(tr("ラスト", "BASE"), 24)
                }
            }
        }
        .id(p)
        .transition(.opacity)
    }

    private func note(_ role: String, _ s: Int) -> some View {
        HStack(spacing: 6) {
            Text(role).font(Theme.label(10, .semibold)).foregroundStyle(Theme.goldDeep).frame(width: 44, alignment: .leading)
            ScentDot(scent: s, size: 14)
            Text(Catalog.scent(s).name).font(Theme.serif(15, .regular)).foregroundStyle(Theme.ink)
        }
    }
}
