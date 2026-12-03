import Foundation
import Observation
import SwiftUI

enum Screen: Hashable { case home, play }

enum SheetKind: String, Identifiable {
    case result, book, days, settings, paywall, howto
    var id: String { rawValue }
}

/// いま遊んでいる注文の種類
enum SessionKind: Hashable {
    /// 毎日の注文（日の鍵、何人目か）
    case daily(String, Int)
    /// 過去の日（Pro。記録には残すが、続けた日数には数えない）
    case past(String, Int)
    /// 練習（いくらでも）
    case practice

    var countsForDay: Bool { if case .daily = self { true } else { false } }
}

/// 仕上がり（または帰られた）の結果
struct Summary: Equatable {
    var kind: SessionKind
    var regular: Int
    var left: Bool
    var score: Int
    var moves: Int
    var par: Int
    var inOrder: Bool
    var cloudy: Int
    var order: [Int]
    var name: String
    /// 新しく開いた話（番号）
    var newStory: Int?
    var dayDone: Bool
    var streak: Int
}

/// 注ぐ動き（0.4 秒）
struct PourFX: Equatable {
    var from: Int
    var to: Int
    var scent: Int
    var id = UUID()
}

@MainActor
@Observable
final class AppModel {
    // MARK: 保存
    let persists: Bool
    var save: SaveData { didSet { if persists && !holdSave { save.store() } } }
    @ObservationIgnored private var holdSave = false
    var onboarded: Bool { didSet { if persists { UserDefaults.standard.set(onboarded, forKey: "onboarded") } } }
    var soundOn: Bool { didSet { if persists { UserDefaults.standard.set(soundOn, forKey: "soundOn") } } }
    var hapticsOn: Bool { didSet { if persists { UserDefaults.standard.set(hapticsOn, forKey: "hapticsOn") } } }
    var flaskStyle: Int { didSet { if persists { UserDefaults.standard.set(flaskStyle, forKey: "flaskStyle") } } }
    var calm: Bool { didSet { if persists { UserDefaults.standard.set(calm, forKey: "calm") } } }

    // MARK: 画面
    var screen: Screen = .home
    var activeSheet: SheetKind?
    var onboardingPage = 0
    var bookTab = 0
    var now: Date
    let calendar = Calendar.current
    /// 撮影の静止画（動きを止める）
    var still = false
    var reduceMotion = false
    var uiTest = false

    // MARK: 課金
    let purchases: PurchaseStore
    var forcePro = false
    var isPro: Bool { forcePro || purchases.entitlements.isPro }
    static let bundleID = Bundle.main.bundleIdentifier ?? "com.enludus.daily.026"
    static let proID = ProductID.pro(bundleID: bundleID)

    // MARK: 遊び
    var session: SessionKind = .practice
    var customer = DayPlan.tutorialCustomer
    var puzzle = Puzzle.tutorial(scents: [24, 6, 0])
    var board = Puzzle.tutorial(scents: [24, 6, 0]).board
    var history: [Board] = []
    var undosLeft = DailyTools.undos
    var resets = 0
    var selected: Int?
    var pendingMix: [Int]?
    var pendingDrop: Int?
    var banner: String?
    var pour: PourFX?
    var shake: Int?
    var hintMove: Move?
    var summary: Summary?
    var practiceSeed: UInt64 = 1

    // MARK: 手応え（数が変わると振動・音）
    var pressTick = 0
    var pourTick = 0
    var pureTick = 0
    var dropTick = 0
    var mixTick = 0
    var wrongTick = 0
    var finishTick = 0
    var leaveTick = 0

    init(persists: Bool = true, now: Date = Date()) {
        self.persists = persists
        self.now = now
        let d = UserDefaults.standard
        save = persists ? SaveData.load() : SaveData()
        onboarded = persists ? d.bool(forKey: "onboarded") : false
        soundOn = persists ? (d.object(forKey: "soundOn") as? Bool ?? true) : true
        hapticsOn = persists ? (d.object(forKey: "hapticsOn") as? Bool ?? true) : true
        flaskStyle = persists ? d.integer(forKey: "flaskStyle") : 0
        calm = persists ? d.bool(forKey: "calm") : false
        purchases = PurchaseStore(productIDs: [Self.proID], proProductIDs: [Self.proID])
        if persists { save.refreshStreak(today: today, yesterday: yesterday) }
    }

    var today: String { Days.key(now, calendar: calendar) }
    var yesterday: String { Days.offset(now, days: -1, calendar: calendar) }
    var todayRecord: DayRecord { save.days[today] ?? DayRecord() }

    func syncPro() {
        if !isPro { calm = false; if flaskStyle != 0 { flaskStyle = 0 } }
    }

    // MARK: 道具の残り

    private var toolDay: String {
        switch session {
        case .daily(let d, _), .past(let d, _): d
        case .practice: today
        }
    }
    var mixesLeft: Int { uiTest ? 9 : max(0, DailyTools.mixes - (save.days[toolDay]?.mixesUsed ?? 0)) }
    var distillsLeft: Int { uiTest ? 9 : max(0, DailyTools.distills - (save.days[toolDay]?.distillUsed ?? 0)) }
    var hintsLeft: Int { uiTest ? 99 : max(0, DailyTools.hints - (save.days[toolDay]?.hintsUsed ?? 0)) }
    var isCalm: Bool { calm && isPro }
    var moves: Int { history.count }
    var patience: Int { puzzle.patience }
    var movesLeft: Int { max(0, patience - moves) }
    var regular: Regular { Catalog.regulars[customer.regular] }

    // MARK: 始める

    func customers(for day: String) -> [Customer] {
        var list = DayPlan.customers(seed: Days.seed(day))
        if day == today && !save.tutorialDone && (save.days[day]?.served ?? 0) == 0 {
            var t = DayPlan.tutorialCustomer
            // その日のほかのお客と同じ常連にならないように
            t.regular = list[0].regular
            list[0] = t
        }
        return list
    }

    func startDaily() {
        pressTick += 1
        let rec = todayRecord
        if rec.done {
            startPractice()
            return
        }
        begin(.daily(today, rec.served), customer: customers(for: today)[rec.served])
    }

    func startPast(_ day: String) {
        guard isPro else { activeSheet = .paywall; return }
        let served = save.days[day]?.served ?? 0
        let idx = served >= DayPlan.customersPerDay ? 0 : served
        begin(.past(day, idx), customer: DayPlan.customers(seed: Days.seed(day))[idx])
    }

    func startPractice() {
        pressTick += 1
        practiceSeed = practiceSeed &* 6364136223846793005 &+ UInt64(save.practiceTotal + 7) &+ UInt64(now.timeIntervalSince1970)
        var rng = SeededRandom(seed: practiceSeed)
        let k = [5, 6, 6, 7][Int(rng.next() % 4)]
        let c = Customer(regular: Int(rng.next() % 12), seed: rng.next(), scents: DayPlan.pickScents(k, rng: &rng, pro: isPro))
        begin(.practice, customer: c)
    }

    /// 作った問題（お客の種ごと）。解き手が重いので、今日のお客は先に画面の外で作っておく
    @ObservationIgnored private var puzzleCache: [UInt64: Puzzle] = [:]
    @ObservationIgnored private var warming = false

    func warmUp() {
        guard !warming else { return }
        let list = customers(for: today).filter { !$0.tutorial && puzzleCache[$0.seed] == nil }
        guard !list.isEmpty else { return }
        warming = true
        Task { [weak self] in
            for c in list {
                let p = await Task.detached(priority: .utility) { DayPlan.puzzle(for: c) }.value
                self?.puzzleCache[c.seed] = p
            }
            self?.warming = false
        }
    }

    func begin(_ kind: SessionKind, customer c: Customer) {
        session = kind
        customer = c
        puzzle = puzzleCache[c.seed] ?? DayPlan.puzzle(for: c)
        puzzleCache[c.seed] = puzzle
        warmUp()
        board = puzzle.board
        history = []
        undosLeft = DailyTools.undos
        resets = 0
        selected = nil
        pendingMix = nil
        pendingDrop = nil
        hintMove = nil
        summary = nil
        pour = nil
        banner = c.tutorial
            ? tr("瓶をタップして、別の瓶をタップすると注げます。", "Tap a vial, then another vial to pour.")
            : nil
        screen = .play
    }

    func quit() {
        pressTick += 1
        selected = nil
        screen = .home
    }

    // MARK: 操作

    func tapVial(_ i: Int) {
        guard !board.finished, summary == nil, board.vials.indices.contains(i) else { return }
        pendingDrop = nil
        guard let from = selected else {
            if board.vials[i].isEmpty {
                shake = i
                return
            }
            selected = i
            pendingMix = nil
            pressTick += 1
            sound(.lift)
            if board.isPure(i) && board.canDrop(i) {
                banner = tr("そろいました。香水瓶をタップして入れます。", "Complete! Tap the perfume bottle to add it.")
            }
            return
        }
        if from == i {
            selected = nil
            pendingMix = nil
            return
        }
        if board.canPour(from, i) {
            commit { $0.pour(from, i) }
            return
        }
        if board.canMix(from, i) {
            if pendingMix == [from, i] {
                guard mixesLeft > 0 else { return }
                commit(mix: true) { $0.pour(from, i, mix: true) }
                save.useTool(day: toolDay) { $0.mixesUsed += 1 }
                return
            }
            if mixesLeft > 0 {
                pendingMix = [from, i]
                wrongTick += 1
                banner = trf("違う香りの上です。もう一度押すと混ぜます（濁る・今日あと %d 回）", "Different scent. Tap again to mix it in (turns cloudy, %d left today)", mixesLeft)
            } else {
                shake = i
                wrongTick += 1
                banner = tr("同じ香りの上か、空き瓶にだけ注げます。", "You can only pour onto the same scent or into an empty vial.")
            }
            return
        }
        // 注げない（満杯）：選び直す
        shake = i
        wrongTick += 1
        if !board.vials[i].isEmpty {
            selected = i
            pendingMix = nil
        }
    }

    /// 香水瓶をタップ（または「香水瓶へ」）
    func tapFlask() {
        guard !board.finished, summary == nil else { return }
        guard let i = selected else {
            banner = tr("4 層そろった瓶を選んでから、香水瓶をタップします。", "Pick a vial with 4 matching layers, then tap the perfume bottle.")
            wrongTick += 1
            return
        }
        guard board.canDrop(i) else {
            wrongTick += 1
            banner = board.isPure(i)
                ? tr("この香りは注文にありません。", "That scent isn't in the order.")
                : tr("4 層とも同じ香りの瓶だけ、香水瓶に入れられます。", "Only a vial with 4 layers of one scent can go in.")
            shake = i
            return
        }
        let s = board.vials[i][0].scent
        if s != board.nextNeeded && pendingDrop != i && !uiTest {
            pendingDrop = i
            wrongTick += 1
            banner = tr("順番が違います（下から ラスト→ミドル→トップ）。もう一度押すと入れます（点が 4 割下がる）", "Wrong order (base → heart → top from the bottom). Tap again to add anyway (−40%)")
            return
        }
        commit { $0.drop(i) }
    }

    func undo() {
        guard let last = history.last, summary == nil else { return }
        guard isCalm || undosLeft > 0 else {
            banner = tr("このお客で戻れるのは 3 回まで。", "Only 3 undos per customer.")
            wrongTick += 1
            return
        }
        if !isCalm { undosLeft -= 1 }
        board = last
        history.removeLast()
        selected = nil
        pendingMix = nil
        pendingDrop = nil
        banner = nil
        pressTick += 1
        sound(.tick)
    }

    func reset() {
        guard summary == nil || summary?.left == true else { return }
        board = puzzle.board
        history = []
        resets += 1
        undosLeft = DailyTools.undos
        selected = nil
        pendingMix = nil
        pendingDrop = nil
        summary = nil
        activeSheet = nil
        banner = tr("はじめから。やり直すと 1 回 10 点ひかれます。", "Restarted. Each restart costs 10 points.")
        pressTick += 1
        sound(.tick)
    }

    func distill() {
        guard distillsLeft > 0 else {
            banner = tr("蒸留は 1 日 1 回です。", "You can distill once a day.")
            wrongTick += 1
            return
        }
        guard let i = selected ?? board.vials.indices.first(where: { board.vials[$0].contains(where: \.cloudy) }) else {
            banner = tr("濁った瓶はありません。", "No cloudy vials.")
            return
        }
        if board.distill(i) {
            save.useTool(day: toolDay) { $0.distillUsed += 1 }
            banner = tr("蒸留して、濁りを消しました。", "Distilled. The cloudiness is gone.")
            pureTick += 1
            sound(.chime)
        } else {
            banner = tr("この瓶は濁っていません。", "This vial isn't cloudy.")
        }
    }

    /// ヒント：最短の次の 1 手を注ぐ
    func hint() {
        guard summary == nil, !board.finished else { return }
        guard hintsLeft > 0 else {
            banner = tr("ヒントは 1 日 3 回です。", "3 hints a day.")
            wrongTick += 1
            return
        }
        guard !thinking else { return }
        thinking = true
        let start = board
        // 解き手は重いことがあるので、画面の外で探す
        Task { [weak self] in
            let move = await Task.detached(priority: .userInitiated) { Solver.shortest(start, limit: 150_000)?.first }.value
            guard let self else { return }
            self.thinking = false
            guard self.board == start, self.summary == nil else { return }
            guard let move else {
                self.banner = tr("この並びからは解けません。戻るか、やり直してください。", "No solution from here. Undo or restart.")
                self.wrongTick += 1
                return
            }
            if !self.uiTest { self.save.useTool(day: self.toolDay) { $0.hintsUsed += 1 } }
            self.selected = nil
            self.commit { $0.apply(move) }
        }
    }

    /// ヒントを探している間
    var thinking = false

    private func commit(mix: Bool = false, _ change: (inout Board) -> Void) {
        let before = board
        var next = board
        change(&next)
        guard next != before else { return }
        history.append(before)
        // 注ぐ動き
        if let d = Self.diff(before, next) {
            pour = PourFX(from: d.0, to: d.1, scent: before.vials[d.0].last?.scent ?? 0)
            let id = pour?.id
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(420))
                if self?.pour?.id == id { self?.pour = nil }
            }
        }
        let dropped = next.flask.count > before.flask.count
        board = next
        selected = nil
        pendingMix = nil
        pendingDrop = nil
        banner = nil
        if dropped {
            dropTick += 1
            sound(.drop)
            if let note = board.flask.last, note.scent != board.order[board.flask.count - 1] {
                banner = tr("順番が違うまま入れました。", "Added out of order.")
            }
        } else if mix {
            mixTick += 1
            sound(.mix)
        } else {
            pourTick += 1
            sound(.pour)
            if let to = Self.diff(before, next)?.1, board.isPure(to) {
                pureTick += 1
                sound(.chime)
                banner = board.canDrop(to)
                    ? trf("%@がそろいました。", "%@ complete.", Catalog.scent(board.vials[to][0].scent).name)
                    : nil
            }
        }
        if board.finished {
            finish()
        } else if !isCalm && moves >= patience {
            customerLeaves()
        } else if board.stuck {
            banner = tr("どこにも注げません。1 手戻るか、やり直してください。", "Nowhere to pour. Undo or restart.")
            wrongTick += 1
        } else if !isCalm && movesLeft <= 3 {
            banner = trf("お客がそわそわしています（あと %d 手）", "The customer is getting restless (%d moves left)", movesLeft)
        }
    }

    /// 注いだ瓶（どこからどこへ）
    static func diff(_ a: Board, _ b: Board) -> (Int, Int)? {
        guard a.flask.count == b.flask.count else {
            if let i = a.vials.indices.first(where: { a.vials[$0].count > b.vials[$0].count }) { return (i, -1) }
            return nil
        }
        guard let from = a.vials.indices.first(where: { a.vials[$0].count > b.vials[$0].count }),
              let to = a.vials.indices.first(where: { a.vials[$0].count < b.vials[$0].count }) else { return nil }
        return (from, to)
    }

    private func finish() {
        let score = Scoring.score(moves: moves, par: puzzle.par, inOrder: board.inOrder, cloudyNotes: board.cloudyNotes, resets: resets)
        let perfume = PerfumeRecord(order: board.flask.map(\.scent), regular: customer.regular, score: score, moves: moves, par: puzzle.par,
                                    inOrder: board.inOrder, cloudy: board.cloudyNotes, seed: customer.seed)
        let storiesBefore = save.storiesOpen(customer.regular)
        var dayDone = false
        switch session {
        case .daily(let day, _):
            save.finishCustomer(day: day, yesterday: Days.offset(now, days: -1, calendar: calendar), score: score, perfume: perfume)
            if customer.tutorial { save.tutorialDone = true }
            dayDone = save.days[day]?.done ?? false
        case .past(let day, _):
            var rec = save.days[day] ?? DayRecord()
            if !rec.done {
                rec.scores.append(score)
                rec.perfumes.append(perfume)
                save.days[day] = rec
            }
            save.record(perfume)
            dayDone = save.days[day]?.done ?? false
        case .practice:
            save.record(perfume)
            save.practiceTotal += 1
        }
        let storiesAfter = save.storiesOpen(customer.regular)
        finishTick += 1
        sound(.finish)
        summary = Summary(kind: session, regular: customer.regular, left: false, score: score, moves: moves, par: puzzle.par,
                          inOrder: board.inOrder, cloudy: board.cloudyNotes, order: board.flask.map(\.scent),
                          name: Catalog.perfumeName(order: board.flask.map(\.scent), seed: customer.seed),
                          newStory: storiesAfter > storiesBefore ? storiesAfter - 1 : nil, dayDone: dayDone, streak: save.streak)
        presentResult()
    }

    private func customerLeaves() {
        leaveTick += 1
        sound(.fail)
        summary = Summary(kind: session, regular: customer.regular, left: true, score: 0, moves: moves, par: puzzle.par,
                          inOrder: false, cloudy: 0, order: board.order, name: "", newStory: nil, dayDone: false, streak: save.streak)
        presentResult()
    }

    private func presentResult() {
        if still || uiTest {
            activeSheet = .result
            return
        }
        // 仕上げの金のふたを見せてから
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            if self?.summary != nil { self?.activeSheet = .result }
        }
    }

    /// 帰ったお客を見送る（0 点で次へ）
    func letGo() {
        guard let s = summary, s.left else { return }
        switch session {
        case .daily(let day, _):
            save.finishCustomer(day: day, yesterday: yesterday, score: 0, perfume: nil)
            summary?.dayDone = save.days[day]?.done ?? false
        case .past(let day, _):
            var rec = save.days[day] ?? DayRecord()
            if !rec.done { rec.scores.append(0) }
            save.days[day] = rec
        case .practice:
            break
        }
        next()
    }

    /// 結果から次へ
    func next() {
        activeSheet = nil
        let s = summary
        summary = nil
        switch session {
        case .daily(let day, _):
            let served = save.days[day]?.served ?? 0
            if served < DayPlan.customersPerDay && s?.dayDone != true {
                begin(.daily(day, served), customer: customers(for: day)[served])
            } else {
                screen = .home
            }
        case .past(let day, _):
            let served = save.days[day]?.served ?? 0
            if served < DayPlan.customersPerDay {
                begin(.past(day, served), customer: DayPlan.customers(seed: Days.seed(day))[served])
            } else {
                screen = .home
            }
        case .practice:
            startPractice()
        }
    }

    func resultClosed() {
        // シートを下に引いて閉じたとき
        guard let s = summary else { return }
        if s.left {
            return
        }
        next()
    }

    // MARK: 音

    func sound(_ cue: SoundBox.Cue) {
        guard !still, !uiTest else { return }
        SoundBox.shared.play(cue, on: soundOn)
    }

    // MARK: 課金

    func buyPro() async {
        guard let product = purchases.products.first(where: { $0.id == Self.proID }) else { return }
        let outcome = await purchases.purchase(product)
        if outcome == .purchased { activeSheet = nil }
        syncPro()
    }

    func restore() async {
        await purchases.restore()
        syncPro()
    }
}
