import Foundation

// 香りの注ぎ分けの決まり（画面から切り離してテストする）。
// 瓶は 4 層まで。上の層（同じ香りが続く分）を、同じ香りの上か空き瓶にだけ注げる（色水ソートの決まり）。
// お客の注文は 3 つの香り（ラスト → ミドル → トップの順に下から重ねる）。
// 4 層そろった「純な瓶」だけを香水瓶に落とせる。落とした瓶は空になる（空き瓶が戻る）。

/// 瓶の容量（層の数）
let vialCapacity = 4

/// 1 層ぶんの香り。濁り（違う香りの上に混ぜて注いだ）を持つ
struct Layer: Hashable, Codable, Sendable {
    var scent: Int
    var cloudy: Bool = false
}

/// 香水瓶に入った 1 つの香り
struct Note: Hashable, Codable, Sendable {
    var scent: Int
    /// 濁った層の数（0〜4）
    var cloudy: Int
}

/// 1 手
enum Move: Hashable, Codable, Sendable {
    /// from の上の層を to に注ぐ
    case pour(Int, Int)
    /// 純な瓶を香水瓶に落とす
    case drop(Int)
}

/// 作業台の状態
struct Board: Hashable, Codable, Sendable {
    /// 瓶（下から上）
    var vials: [[Layer]]
    /// 注文（香水瓶に下から重ねる順：ラスト・ミドル・トップ）
    var order: [Int]
    /// 香水瓶に入った香り（下から）
    var flask: [Note] = []

    init(vials: [[Layer]], order: [Int]) {
        self.vials = vials
        self.order = order
    }

    init(scents: [[Int]], order: [Int]) {
        self.init(vials: scents.map { $0.map { Layer(scent: $0) } }, order: order)
    }

    var finished: Bool { flask.count >= order.count }

    /// 次に落とすべき香り（注文の順）
    var nextNeeded: Int? { finished ? nil : order[flask.count] }

    /// 注文の順どおりに重ねたか（仕上がったあとで見る）
    var inOrder: Bool { flask.map(\.scent) == order }

    var cloudyNotes: Int { flask.filter { $0.cloudy > 0 }.count }

    func top(_ i: Int) -> (scent: Int, count: Int)? {
        guard vials.indices.contains(i), let last = vials[i].last else { return nil }
        var n = 0
        for layer in vials[i].reversed() {
            if layer.scent == last.scent { n += 1 } else { break }
        }
        return (last.scent, n)
    }

    func isPure(_ i: Int) -> Bool {
        guard vials.indices.contains(i) else { return false }
        let v = vials[i]
        return v.count == vialCapacity && v.allSatisfy { $0.scent == v[0].scent }
    }

    /// 決まりどおりに注げるか（同じ香りの上か空き瓶）
    func canPour(_ from: Int, _ to: Int) -> Bool {
        guard from != to, vials.indices.contains(from), vials.indices.contains(to),
              let t = top(from), vials[to].count < vialCapacity else { return false }
        if let dest = vials[to].last { return dest.scent == t.scent }
        return true
    }

    /// 違う香りの上に混ぜて注げるか（うっかり。濁る）
    func canMix(_ from: Int, _ to: Int) -> Bool {
        guard from != to, vials.indices.contains(from), vials.indices.contains(to),
              let t = top(from), let dest = vials[to].last, vials[to].count < vialCapacity else { return false }
        return dest.scent != t.scent
    }

    /// 香水瓶に落とせるか（純な瓶で、注文の香りのうちまだ入れていないもの）
    func canDrop(_ i: Int) -> Bool {
        guard !finished, isPure(i) else { return false }
        let s = vials[i][0].scent
        return order.contains(s) && !flask.contains { $0.scent == s }
    }

    /// 注ぐ。動いた層の数を返す（注げなければ 0）
    @discardableResult
    mutating func pour(_ from: Int, _ to: Int, mix: Bool = false) -> Int {
        guard mix ? canMix(from, to) : canPour(from, to), let t = top(from) else { return 0 }
        let n = min(t.count, vialCapacity - vials[to].count)
        for _ in 0..<n {
            var layer = vials[from].removeLast()
            if mix { layer.cloudy = true }
            vials[to].append(layer)
        }
        return n
    }

    @discardableResult
    mutating func drop(_ i: Int) -> Bool {
        guard canDrop(i) else { return false }
        let v = vials[i]
        flask.append(Note(scent: v[0].scent, cloudy: v.filter(\.cloudy).count))
        vials[i] = []
        return true
    }

    /// 蒸留：瓶の濁りを消す
    mutating func distill(_ i: Int) -> Bool {
        guard vials.indices.contains(i), vials[i].contains(where: \.cloudy) else { return false }
        for k in vials[i].indices { vials[i][k].cloudy = false }
        return true
    }

    @discardableResult
    mutating func apply(_ move: Move) -> Bool {
        switch move {
        case .pour(let a, let b): pour(a, b) > 0
        case .drop(let i): drop(i)
        }
    }

    /// 決まりどおりの手（意味のない手：純な瓶を空き瓶へ移す、は除く）。落とすのは注文の順の香りだけ
    func legalMoves(inOrderOnly: Bool = true) -> [Move] {
        var result: [Move] = []
        for i in vials.indices where canDrop(i) {
            if !inOrderOnly || vials[i][0].scent == nextNeeded { result.append(.drop(i)) }
        }
        for a in vials.indices where !vials[a].isEmpty {
            let uniform = vials[a].allSatisfy { $0.scent == vials[a][0].scent }
            for b in vials.indices where canPour(a, b) {
                if vials[b].isEmpty && uniform { continue }
                result.append(.pour(a, b))
            }
        }
        return result
    }

    /// どこにも注げず、落とせもしない（詰み）
    var stuck: Bool { !finished && legalMoves(inOrderOnly: false).isEmpty }

    /// 解き手のための鍵（瓶の並びは関係ない）
    var key: [UInt32] {
        var ks = vials.map { v -> UInt32 in
            var k = UInt32(v.count)
            for l in v { k = k << 6 | UInt32(l.scent + 1) }
            return k
        }
        ks.sort()
        var done: UInt64 = 0
        for n in flask { done |= 1 << UInt64(n.scent) }
        ks.append(UInt32(truncatingIfNeeded: done))
        ks.append(UInt32(truncatingIfNeeded: done >> 32))
        return ks
    }
}

/// 解き手（テストと、ヒントと、問題が解けるかの保証に使う）
enum Solver {
    /// 幅優先で最短の手順。濁りは見ない。落とすのは注文の順（まだ入れていない香りの中で、注文の先のもの）
    static func shortest(_ start: Board, limit: Int = 400_000) -> [Move]? {
        if start.finished { return [] }
        var seen: Set<[UInt32]> = [start.key]
        var parents: [[UInt32]: ([UInt32], Move)] = [:]
        var boards: [[UInt32]: Board] = [start.key: start]
        var queue: [[UInt32]] = [start.key]
        var head = 0
        while head < queue.count {
            let key = queue[head]
            head += 1
            guard let board = boards.removeValue(forKey: key) else { continue }
            let need = board.order.first { s in !board.flask.contains { $0.scent == s } }
            for move in board.legalMoves(inOrderOnly: false) {
                if case .drop(let i) = move, board.vials[i][0].scent != need { continue }
                var next = board
                next.apply(move)
                let nk = next.key
                if seen.contains(nk) { continue }
                seen.insert(nk)
                parents[nk] = (key, move)
                if next.finished {
                    var path: [Move] = [move]
                    var k = key
                    while let entry = parents[k] {
                        path.append(entry.1)
                        k = entry.0
                    }
                    return path.reversed()
                }
                boards[nk] = next
                queue.append(nk)
                if seen.count > limit { return nil }
            }
        }
        return nil
    }

    /// 近い瓶から注ぐだけの解き手（先を読まない）。落とせるならすぐ落とす。解けなければ nil
    static func greedy(_ start: Board, maxMoves: Int = 200) -> Int? {
        var board = start
        var seen: Set<[UInt32]> = [board.key]
        var n = 0
        while !board.finished && n < maxMoves {
            let moves = board.legalMoves()
            if let d = moves.first(where: { if case .drop = $0 { true } else { false } }) {
                board.apply(d)
                n += 1
                continue
            }
            let fresh = moves.compactMap { m -> (Move, Board, Int, Int)? in
                guard case .pour(let a, let b) = m else { return nil }
                var next = board
                next.apply(m)
                return seen.contains(next.key) ? nil : (m, next, abs(a - b), a)
            }.sorted { ($0.2, $0.3) < ($1.2, $1.3) }
            guard let pick = fresh.first else { return nil }
            board = pick.1
            seen.insert(board.key)
            n += 1
        }
        return board.finished ? n : nil
    }

    /// でたらめに注ぐ（落とせるときは落とす）。手数の上限までに仕上がれば true
    static func random(_ start: Board, patience: Int, rng: inout SeededRandom) -> Bool {
        var board = start
        var n = 0
        while !board.finished {
            let moves = board.legalMoves()
            if moves.isEmpty || n >= patience { return false }
            if let d = moves.first(where: { if case .drop = $0 { true } else { false } }) {
                board.apply(d)
            } else {
                board.apply(moves[Int(rng.next() % UInt64(moves.count))])
            }
            n += 1
        }
        return true
    }
}

/// 点の決まり
enum Scoring {
    /// 1 手多いごとに引く
    static let perExtraMove = 4
    /// 順番違いの掛け率（4 割下がる）
    static let wrongOrderFactor = 0.6
    static let perCloudyNote = 10
    static let perReset = 10

    static func score(moves: Int, par: Int, inOrder: Bool, cloudyNotes: Int, resets: Int) -> Int {
        var base = Double(max(40, 100 - perExtraMove * max(0, moves - par)))
        if !inOrder { base = (base * wrongOrderFactor).rounded() }
        let s = Int(base) - perCloudyNote * cloudyNotes - perReset * resets
        return max(10, s)
    }

    static func stars(_ score: Int) -> Int { score >= 90 ? 3 : (score >= 70 ? 2 : 1) }

    /// お客の待てる手数
    static func patience(par: Int) -> Int { Int((Double(par) * 1.6).rounded(.up)) }
}

/// 決まった種から同じ並びを作る乱数（SplitMix64）
struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// 1 人のお客の問題
struct Puzzle: Hashable, Codable, Sendable {
    var board: Board
    /// 最短の手数（解き手）
    var par: Int
    var patience: Int { Scoring.patience(par: par) }

    /// 香りを k 種（4 層ずつ）、空き瓶 2 本。始めから純な瓶はない。解き手で解けるものだけ
    static func generate(seed: UInt64, scents: [Int], orderCount: Int = 3) -> Puzzle {
        var rng = SeededRandom(seed: seed)
        for _ in 0..<60 {
            var units = scents.flatMap { Array(repeating: $0, count: vialCapacity) }
            units.shuffle(using: &rng)
            var vials: [[Int]] = stride(from: 0, to: units.count, by: vialCapacity).map { Array(units[$0..<$0 + vialCapacity]) }
            if vials.contains(where: { v in v.allSatisfy { $0 == v[0] } }) { continue }
            vials += [[], []]
            let order = Array(scents.shuffled(using: &rng).prefix(orderCount))
            let board = Board(scents: vials, order: order)
            // 先読みが効く問題だけを出す（近い瓶から注ぐだけだと、最短より 2 割以上多くかかるか解けない）
            if let path = Solver.shortest(board), path.count >= 6,
               Solver.greedy(board).map({ Double($0) >= Double(path.count) * 1.2 }) ?? true {
                return Puzzle(board: board, par: path.count)
            }
        }
        // ここには来ない想定（空き瓶 2 本ならほぼ必ず解ける）。念のため、やさしい形
        return tutorial(scents: Array(scents.prefix(3)))
    }

    /// はじめてのお客（手で作った 3 種の問題。最短 9 手）
    static func tutorial(scents: [Int]) -> Puzzle {
        let s = scents.count >= 3 ? scents : [0, 1, 2]
        let (a, b, c) = (s[0], s[1], s[2])  // a=ラスト(白檀など) b=ミドル c=トップ
        let board = Board(scents: [[a, a, b, c], [a, a, c, b], [b, b, c, c], [], []], order: [a, b, c])
        return Puzzle(board: board, par: Solver.shortest(board)?.count ?? 9)
    }
}
