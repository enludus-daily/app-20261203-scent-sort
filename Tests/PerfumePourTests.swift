import Foundation
import Testing
@testable import PerfumePour

/// 決まった数日ぶんのお客（テストで共有。生成に解き手を使うので 1 回だけ作る）
enum Sample {
    static let days = (3...10).map { String(format: "2026-12-%02d", $0) }
    static let puzzles: [Puzzle] = days.flatMap { d in DayPlan.customers(seed: Days.seed(d)).map(DayPlan.puzzle(for:)) }
}

struct BoardTests {
    let lemon = 0, rose = 6, wood = 24

    @Test func pourMovesTheWholeTopRunOntoTheSameScent() {
        var b = Board(scents: [[wood, rose, rose], [rose], []], order: [wood, rose, lemon])
        #expect(b.canPour(0, 1))
        let moved = b.pour(0, 1)
        #expect(moved == 2)
        #expect(b.vials[0].map(\.scent) == [wood])
        #expect(b.vials[1].map(\.scent) == [rose, rose, rose])
    }

    @Test func cannotPourOntoADifferentScentOrIntoAFullVial() {
        let b = Board(scents: [[wood], [rose], [lemon, lemon, lemon, lemon]], order: [wood, rose, lemon])
        #expect(!b.canPour(0, 1))
        #expect(!b.canPour(0, 2))
        #expect(b.canMix(0, 1))
    }

    @Test func pourStopsWhenTheTargetIsFull() {
        var b = Board(scents: [[rose, rose, rose], [rose, rose]], order: [rose])
        let moved = b.pour(0, 1)
        #expect(moved == 2)
        #expect(b.vials[0].count == 1)
        #expect(b.isPure(1))
    }

    @Test func mixingMakesTheLayersCloudyAndDistillClearsThem() {
        var b = Board(scents: [[wood], [rose]], order: [wood, rose, lemon])
        let moved = b.pour(0, 1, mix: true)
        #expect(moved == 1)
        #expect(b.vials[1].last?.cloudy == true)
        let cleared = b.distill(1)
        #expect(cleared)
        #expect(b.vials[1].allSatisfy { !$0.cloudy })
    }

    @Test func onlyAPureVialOfAnOrderedScentCanBeDropped() {
        var b = Board(scents: [[wood, wood, wood, wood], [rose, rose, rose, lemon], [lemon, lemon, lemon, lemon]], order: [wood, rose, lemon])
        #expect(b.canDrop(0))
        #expect(!b.canDrop(1))
        let dropped = b.drop(0)
        #expect(dropped)
        #expect(b.vials[0].isEmpty)
        #expect(b.flask.map(\.scent) == [wood])
        #expect(!b.canDrop(0))
    }

    @Test func outOfOrderDropIsAllowedButNotInOrder() {
        var b = Board(scents: [[wood, wood, wood, wood], [rose, rose, rose, rose], [lemon, lemon, lemon, lemon]], order: [wood, rose, lemon])
        b.drop(2); b.drop(0); b.drop(1)
        #expect(b.finished)
        #expect(!b.inOrder)
    }

    @Test func noMovesMeansStuck() {
        let b = Board(scents: [[wood, rose, wood, rose], [rose, wood, rose, wood]], order: [wood, rose])
        #expect(b.stuck)
    }

    @Test func tutorialIsSolvableInNineMoves() {
        let p = Puzzle.tutorial(scents: [wood, rose, lemon])
        #expect(p.par == 9)
        var b = p.board
        for m in Solver.shortest(b) ?? [] {
            let ok = b.apply(m)
            #expect(ok)
        }
        #expect(b.finished && b.inOrder)
    }
}

struct PuzzleTests {
    @Test func everyGeneratedCustomerIsSolvableAndStartsMixed() {
        for p in Sample.puzzles {
            #expect(p.par >= 6)
            #expect(!p.board.vials.indices.contains { p.board.isPure($0) })
            #expect(p.board.vials.filter(\.isEmpty).count == 2)
            var b = p.board
            let path = Solver.shortest(b)
            #expect(path?.count == p.par)
            for m in path ?? [] { b.apply(m) }
            #expect(b.finished && b.inOrder)
        }
    }

    @Test func sameDayGivesSameCustomers() {
        let a = DayPlan.customers(seed: Days.seed("2026-12-03"))
        let b = DayPlan.customers(seed: Days.seed("2026-12-03"))
        #expect(a == b)
        #expect(Set(a.map(\.regular)).count == DayPlan.customersPerDay)
        #expect(a.map { $0.scents.count } == DayPlan.sizes)
    }

    @Test func dailyUsesOnlyFreeScentsFromDistinctFamilies() {
        for d in Sample.days {
            for c in DayPlan.customers(seed: Days.seed(d)) {
                #expect(c.scents.allSatisfy { Catalog.scent($0).isFree })
                #expect(Set(c.scents.map { $0 / 6 }).count == c.scents.count)
            }
        }
    }

    /// うれしい：先を読んで空き瓶を使えば少ない手数で仕上がる（近い瓶から注ぐだけより平均 30% 以上少ない）
    @Test func planningAheadSavesAtLeastThirtyPercent() {
        var ratios: [Double] = []
        for p in Sample.puzzles {
            if let g = Solver.greedy(p.board) { ratios.append(Double(g) / Double(p.par)) }
        }
        let mean = ratios.reduce(0, +) / Double(max(1, ratios.count))
        #expect(!ratios.isEmpty)
        #expect(mean >= 1.3, "近い瓶から注ぐだけの手数 / 最短 = \(mean)")
    }

    /// 怖い：でたらめに注ぐと、お客の待てる手数のうちに 3〜5 割は仕上がらない（詰む・帰られる）
    @Test func randomPouringFailsThirtyToFiftyPercent() {
        var rng = SeededRandom(seed: 99)
        var fails = 0, total = 0
        for p in Sample.puzzles {
            for _ in 0..<12 {
                if !Solver.random(p.board, patience: p.patience, rng: &rng) { fails += 1 }
                total += 1
            }
        }
        let rate = Double(fails) / Double(total)
        #expect(rate >= 0.3 && rate <= 0.5, "でたらめの失敗率 = \(rate)")
    }

    /// 解き手は、どのお客も待てる手数のうちに仕上げる
    @Test func patienceAlwaysCoversTheBestSolution() {
        for p in Sample.puzzles { #expect(p.patience > p.par) }
    }
}

struct ScoringTests {
    @Test func perfectIsAHundredAndThreeStars() {
        let s = Scoring.score(moves: 14, par: 14, inOrder: true, cloudyNotes: 0, resets: 0)
        #expect(s == 100)
        #expect(Scoring.stars(s) == 3)
    }

    /// 惜しい：順番を無視すると点が 4 割下がる
    @Test func wrongOrderCostsFortyPercent() {
        for extra in [0, 3, 6] {
            let ok = Scoring.score(moves: 16 + extra, par: 16, inOrder: true, cloudyNotes: 0, resets: 0)
            let ng = Scoring.score(moves: 16 + extra, par: 16, inOrder: false, cloudyNotes: 0, resets: 0)
            #expect(Double(ng) == (Double(ok) * 0.6).rounded())
        }
    }

    @Test func extraMovesCloudAndResetsLowerTheScoreButNeverBelowTen() {
        #expect(Scoring.score(moves: 20, par: 16, inOrder: true, cloudyNotes: 0, resets: 0) == 84)
        #expect(Scoring.score(moves: 16, par: 16, inOrder: true, cloudyNotes: 1, resets: 1) == 80)
        #expect(Scoring.score(moves: 99, par: 16, inOrder: false, cloudyNotes: 3, resets: 5) == 10)
    }

    @Test func patienceIsAboutHalfAgainTheBest() {
        #expect(Scoring.patience(par: 10) == 16)
        #expect(Scoring.patience(par: 20) == 32)
    }
}

struct ProgressTests {
    func perfume(_ score: Int, regular: Int = 0) -> PerfumeRecord {
        PerfumeRecord(order: [24, 6, 0], regular: regular, score: score, moves: 10, par: 10, inOrder: true, cloudy: 0, seed: 1)
    }

    @Test func fiveGuestsCompleteTheDayAndExtendTheStreak() {
        var s = SaveData()
        s.streak = 3
        s.lastDaily = "2026-12-02"
        for i in 0..<5 { s.finishCustomer(day: "2026-12-03", yesterday: "2026-12-02", score: 90, perfume: perfume(90, regular: i)) }
        #expect(s.days["2026-12-03"]?.done == true)
        #expect(s.streak == 4)
        #expect(s.bestStreak == 4)
        // 6 人目は数えない
        s.finishCustomer(day: "2026-12-03", yesterday: "2026-12-02", score: 90, perfume: perfume(90))
        #expect(s.days["2026-12-03"]?.served == 5)
        #expect(s.streak == 4)
    }

    @Test func aMissedDayResetsTheStreak() {
        var s = SaveData()
        s.streak = 6
        s.lastDaily = "2026-11-30"
        s.refreshStreak(today: "2026-12-03", yesterday: "2026-12-02")
        #expect(s.streak == 0)
    }

    @Test func aGuestWhoLeftCountsAsServedWithZero() {
        var s = SaveData()
        s.finishCustomer(day: "d", yesterday: "y", score: 0, perfume: nil)
        #expect(s.days["d"]?.served == 1)
        #expect(s.perfumesTotal == 0)
    }

    @Test func masteryAndStoriesGrowWithUse() {
        var s = SaveData()
        for _ in 0..<3 { s.record(perfume(95, regular: 4)) }
        #expect(s.mastery(24) == 2)
        #expect(s.mastery(1) == 0)
        #expect(s.storiesOpen(4) == 2)
        #expect(s.threeStarTotal == 3)
        #expect(s.discovered == 3)
    }

    @Test func saveRoundTrips() throws {
        var s = SaveData()
        s.record(perfume(80))
        s.useTool(day: "d") { $0.mixesUsed = 2 }
        let data = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(SaveData.self, from: data) == s)
    }
}

struct CatalogTests {
    @Test func fortyEightScentsTwentyFourFreeTwelveRegulars() {
        #expect(Catalog.scents.count == 48)
        #expect(Catalog.scents.filter(\.isFree).count == 24)
        #expect(Catalog.scents.enumerated().allSatisfy { $0.offset == $0.element.id })
        #expect(Catalog.regulars.count == 12)
        #expect(Catalog.regulars.allSatisfy { $0.storyJa.count == 3 && $0.storyEn.count == 3 })
        #expect(Catalog.scents.allSatisfy { !$0.en.isEmpty && !$0.noteEn.isEmpty })
    }
}
