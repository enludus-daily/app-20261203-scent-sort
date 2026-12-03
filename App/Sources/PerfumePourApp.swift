import SwiftUI
import UIKit

@main
struct PerfumePourApp: App {
    private let model = Launch.shared

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        ZStack {
            if !model.onboarded {
                OnboardingView().transition(.opacity)
            } else if model.screen == .play {
                PlayView().transition(.opacity)
            } else {
                HomeView().transition(.opacity)
            }
        }
        // シートが出ている間（閉じ終わるまで）は、下の画面を読み上げ・UI テストの対象から外す
        .accessibilityHidden(model.activeSheet != nil || model.sheetOnScreen)
        .animation(Launch.isFreshUITest ? nil : .easeOut(duration: 0.25), value: model.screen)
        .transaction { t in
            if Launch.isFreshUITest {
                t.disablesAnimations = true
                t.animation = nil
            }
        }
        .environment(model)
        // 明るい調香室を自前で描くので、ライトに固定する
        .preferredColorScheme(.light)
        .sheet(item: $model.activeSheet, onDismiss: {
            if model.summary != nil && model.activeSheet == nil { model.resultClosed() }
        }) { sheet in
            SheetContent(sheet: sheet)
                .onAppear { model.sheetOnScreen = true }
                .onDisappear { model.sheetOnScreen = false }
                .environment(model)
                .environment(\.locale, Lang.locale)
                .presentationCornerRadius(Theme.radiusL)
                .presentationDetents(sheet == .result ? [.large] : [.large])
                .interactiveDismissDisabled(sheet == .result && model.summary?.left == true)
        }
        // 手応えの表（README）：押す・注ぐ・そろう・香水瓶に入る・混ぜる・注げない・仕上がる・帰られる
        .sensoryFeedback(trigger: model.pressTick) { _, _ in model.hapticsOn ? .selection : nil }
        .sensoryFeedback(trigger: model.pourTick) { _, _ in model.hapticsOn ? .impact(flexibility: .soft, intensity: 0.45) : nil }
        .sensoryFeedback(trigger: model.pureTick) { _, _ in model.hapticsOn ? .impact(weight: .medium, intensity: 0.8) : nil }
        .sensoryFeedback(trigger: model.dropTick) { _, _ in model.hapticsOn ? .impact(weight: .heavy, intensity: 0.7) : nil }
        .sensoryFeedback(trigger: model.mixTick) { _, _ in model.hapticsOn ? .warning : nil }
        .sensoryFeedback(trigger: model.wrongTick) { _, _ in model.hapticsOn ? .impact(flexibility: .rigid, intensity: 0.35) : nil }
        .sensoryFeedback(trigger: model.finishTick) { _, _ in model.hapticsOn ? .success : nil }
        .sensoryFeedback(trigger: model.leaveTick) { _, _ in model.hapticsOn ? .error : nil }
        .modifier(WideOverride(on: Launch.scene == "wide" || Launch.scene == "widehome"))
        .task { await Launch.run(model) }
        .task {
            await model.purchases.load()
            model.syncPro()
        }
        .onAppear { model.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, v in model.reduceMotion = v }
        .onChange(of: scenePhase) { _, phase in
            guard !model.still, !Launch.isDemo, !Launch.isFreshUITest, phase == .active else { return }
            model.now = Date()
            model.save.refreshStreak(today: model.today, yesterday: model.yesterday)
        }
        .environment(\.locale, Lang.locale)
    }
}

/// 撮影の場面 wide だけ、広い画面の並べ方（size class regular）を強制する（Duo の内側は CI で描かれないため）
struct WideOverride: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on {
            GeometryReader { geo in
                let target: CGFloat = 820
                let scale = geo.size.width / target
                content
                    .environment(\.horizontalSizeClass, .regular)
                    .frame(width: target, height: geo.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
            }
        } else {
            content
        }
    }
}

/// 起動の仕方：ふつう・撮影（-screenshotScene <名前>）・デモ（-demo）・UI テスト（-uiTestFresh）。
/// 撮影とデモは見本のデータで動かし、保存されたデータを書き換えない
@MainActor
enum Launch {
    /// 撮る画面の名前。後ろに _ja を付けると日本語で撮る（CI のシミュレータは英語のため）
    static var scene: String? {
        var value = UserDefaults.standard.string(forKey: "screenshotScene") ?? ""
        if value.hasSuffix("_ja") { value = String(value.dropLast(3)) }
        return value.isEmpty || value == "launch" ? nil : value
    }

    static var forcesJapanese: Bool {
        UserDefaults.standard.string(forKey: "screenshotScene")?.hasSuffix("_ja") ?? false
    }

    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    static var isFreshUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestFresh") }

    static let shared: AppModel = makeModel()

    /// 撮影の日（決まった日にして、毎回同じお客になるように）
    static func stageDate() -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 21, minute: 0)) ?? Date()
    }

    static func makeModel() -> AppModel {
        Lang.forcedJapanese = forcesJapanese
        if isFreshUITest {
            // シートの出入りの動きを止める（閉じかけのシートの下で、主なボタンが「押せない」と判定されないように）
            UIView.setAnimationsEnabled(false)
            let model = AppModel(persists: false, now: stageDate())
            model.uiTest = true
            model.soundOn = false
            return model
        }
        guard isDemo || scene != nil else { return AppModel() }
        let model = AppModel(persists: false, now: stageDate())
        model.still = scene != nil
        let name = scene ?? ""
        model.onboarded = !name.hasPrefix("onboarding")
        model.onboardingPage = name == "onboarding2" ? 1 : (name == "onboarding3" ? 2 : 0)
        if name != "empty" && !name.hasPrefix("onboarding") {
            model.save = sampleSave(model)
        }
        return model
    }

    /// 見本：遊んで 6 日目くらい。今日は 2 人仕上げた
    static func sampleSave(_ model: AppModel) -> SaveData {
        var s = SaveData()
        s.tutorialDone = true
        s.streak = 5
        s.bestStreak = 9
        s.lastDaily = model.yesterday
        var rng = SeededRandom(seed: 42)
        for back in 1...6 {
            let day = Days.offset(model.now, days: -back, calendar: model.calendar)
            let list = DayPlan.customers(seed: Days.seed(day))
            for c in list where back != 4 {
                let score = 70 + Int(rng.next() % 31)
                let order = Array(c.scents.prefix(3))
                s.finishCustomer(day: day, yesterday: "", score: score,
                                 perfume: PerfumeRecord(order: order, regular: c.regular, score: score, moves: 18, par: 16, inOrder: true, cloudy: 0, seed: c.seed))
            }
        }
        s.streak = 5
        s.lastDaily = model.yesterday
        let today = DayPlan.customers(seed: Days.seed(model.today))
        for c in today.prefix(2) {
            let score = c.regular % 2 == 0 ? 96 : 84
            s.finishCustomer(day: model.today, yesterday: model.yesterday, score: score,
                             perfume: PerfumeRecord(order: Array(c.scents.prefix(3)), regular: c.regular, score: score, moves: 17, par: 16, inOrder: true, cloudy: 0, seed: c.seed))
        }
        s.useTool(day: model.today) { $0.hintsUsed = 1 }
        return s
    }

    /// 今日の注文の n 人目を始め、最短の手順を steps 手まで進める
    static func advance(_ model: AppModel, guest: Int, steps: Int, kind: SessionKind? = nil, customer: Customer? = nil) {
        let c = customer ?? model.customers(for: model.today)[guest]
        model.begin(kind ?? .daily(model.today, guest), customer: c)
        let path = Solver.shortest(model.board) ?? []
        for m in path.prefix(steps) {
            model.history.append(model.board)
            model.board.apply(m)
        }
        model.banner = nil
    }

    static func run(_ model: AppModel) async {
        if isDemo {
            await Demo.play(model)
            return
        }
        guard let scene else { return }
        if scene.hasPrefix("onboarding") { return }
        switch scene {
        case "play", "wide":
            advance(model, guest: 2, steps: 5)
        case "select":
            advance(model, guest: 2, steps: 7)
            model.selected = model.board.vials.indices.first { !model.board.vials[$0].isEmpty }
            model.banner = tr("注ぐ先の瓶をタップ", "Tap where to pour")
        case "mix":
            advance(model, guest: 2, steps: 3)
            if let pair = mixPair(model.board) {
                model.history.append(model.board)
                model.board.pour(pair.0, pair.1, mix: true)
                model.save.useTool(day: model.today) { $0.mixesUsed = 1 }
            }
            model.banner = trf("違う香りの上です。もう一度押すと混ぜます（濁る・今日あと %d 回）", "Different scent. Tap again to mix it in (turns cloudy, %d left today)", 1)
        case "late":
            let path = Solver.shortest(DayPlan.puzzle(for: model.customers(for: model.today)[2]).board) ?? []
            advance(model, guest: 2, steps: max(0, path.count - 2))
        case "tutorial":
            model.save = SaveData()
            model.begin(.daily(model.today, 0), customer: DayPlan.tutorialCustomer)
        case "result":
            advance(model, guest: 2, steps: 999)
            model.summary = Summary(kind: .daily(model.today, 2), regular: model.customer.regular, left: false, score: 92, moves: model.puzzle.par + 2,
                                    par: model.puzzle.par, inOrder: true, cloudy: 0, order: model.board.order,
                                    name: Catalog.perfumeName(order: model.board.order, seed: model.customer.seed), newStory: 1, dayDone: false, streak: 5)
            model.forcePro = true
            model.activeSheet = .result
        case "fail":
            advance(model, guest: 3, steps: 2)
            model.summary = Summary(kind: .daily(model.today, 3), regular: model.customer.regular, left: true, score: 0, moves: model.patience,
                                    par: model.puzzle.par, inOrder: false, cloudy: 0, order: model.board.order, name: "", newStory: nil, dayDone: false, streak: 5)
            model.activeSheet = .result
        case "pro":
            model.forcePro = true
            var rng = SeededRandom(seed: 9)
            let c = Customer(regular: 6, seed: 4242, scents: DayPlan.pickScents(7, rng: &rng, pro: true))
            advance(model, guest: 0, steps: 4, kind: .practice, customer: c)
        case "book": model.activeSheet = .book
        case "regulars":
            model.bookTab = 1
            model.activeSheet = .book
        case "days": model.activeSheet = .days
        case "settings": model.activeSheet = .settings
        case "paywall": model.activeSheet = .paywall
        case "howto": model.activeSheet = .howto
        default: break
        }
    }

    static func mixPair(_ b: Board) -> (Int, Int)? {
        for a in b.vials.indices {
            for c in b.vials.indices where b.canMix(a, c) { return (a, c) }
        }
        return nil
    }
}

/// デモの再生（YouTube の録画用。人の操作なしで約 18 秒）
/// ホームの見本 → 今日のお客 → 瓶を持ち上げて注ぐ → そろって香水瓶へ → 金のふたで仕上がる
@MainActor
enum Demo {
    static func play(_ model: AppModel) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
        model.soundOn = true
        model.onboarded = true
        await wait(2.2)
        model.save.tutorialDone = true
        model.startDaily()
        await wait(1.2)
        let path = Solver.shortest(model.board) ?? []
        let start = Date()
        for move in path {
            guard Date().timeIntervalSince(start) < 15 else { break }
            switch move {
            case .pour(let a, let b):
                model.tapVial(a)
                await wait(0.35)
                model.tapVial(b)
                await wait(0.55)
            case .drop(let i):
                model.tapVial(i)
                await wait(0.35)
                model.tapFlask()
                await wait(0.7)
            }
        }
    }
}
