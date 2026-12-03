import Foundation

// 手で用意した中身：香り 48（8 つの系統 × 6。無料は各系統の 3 つ = 24）、常連 12 人と話、香水の名前。

/// 香りの系統（色の段階。1 つの問題には違う系統の香りだけを出し、層の色を見分けやすくする）
struct Family: Sendable {
    let ja: String
    let en: String
    /// 層の色（RGB 0〜1）。乳白とパステル
    let rgb: (Double, Double, Double)
}

struct Scent: Sendable, Identifiable {
    let id: Int
    let ja: String
    let en: String
    let noteJa: String
    let noteEn: String

    var family: Int { id / 6 }
    var variant: Int { id % 6 }
    /// 無料で出る香り（各系統の 3 つ）
    var isFree: Bool { variant < 3 }
    var name: String { tr(ja, en) }
    var note: String { Lang.isJapanese ? noteJa : noteEn }

    /// 同じ系統の中で少しずつ明るさを変える
    var rgb: (Double, Double, Double) {
        let base = Catalog.families[family].rgb
        let shift = [0.0, 0.06, -0.06, 0.1, -0.1, 0.03][variant]
        func c(_ v: Double) -> Double { min(1, max(0, v + shift)) }
        return (c(base.0), c(base.1), c(base.2))
    }
}

struct Regular: Sendable, Identifiable {
    let id: Int
    let ja: String
    let en: String
    let roleJa: String
    let roleEn: String
    /// 注文の一言
    let askJa: String
    let askEn: String
    /// 話（来た回数 1・3・6 で開く。2 つめからは Pro）
    let storyJa: [String]
    let storyEn: [String]

    var name: String { Lang.isJapanese ? ja : en }
    var role: String { Lang.isJapanese ? roleJa : roleEn }
    var ask: String { Lang.isJapanese ? askJa : askEn }
    func story(_ i: Int) -> String { Lang.isJapanese ? storyJa[i] : storyEn[i] }

    /// 話が開く来た回数
    static let storyVisits = [1, 3, 6]
}

enum Catalog {
    static let families: [Family] = [
        Family(ja: "柑橘", en: "Citrus", rgb: (0.96, 0.84, 0.44)),
        Family(ja: "花", en: "Floral", rgb: (0.94, 0.64, 0.72)),
        Family(ja: "すみれ色", en: "Violet", rgb: (0.72, 0.64, 0.88)),
        Family(ja: "緑", en: "Green", rgb: (0.60, 0.82, 0.64)),
        Family(ja: "木", en: "Woody", rgb: (0.76, 0.60, 0.46)),
        Family(ja: "甘い", en: "Gourmand", rgb: (0.96, 0.72, 0.48)),
        Family(ja: "水", en: "Aquatic", rgb: (0.56, 0.78, 0.90)),
        Family(ja: "実", en: "Berry", rgb: (0.84, 0.44, 0.52)),
    ]

    private static func s(_ id: Int, _ ja: String, _ en: String, _ nja: String, _ nen: String) -> Scent {
        Scent(id: id, ja: ja, en: en, noteJa: nja, noteEn: nen)
    }

    static let scents: [Scent] = [
        // 柑橘
        s(0, "レモン", "Lemon", "最初のひと吹きで目がさめる、明るい酸っぱさ。", "A bright sour spark that wakes you up."),
        s(1, "ベルガモット", "Bergamot", "紅茶の香りづけにも使う、少し苦い柑橘。", "The bittersweet citrus of black tea."),
        s(2, "ゆず", "Yuzu", "冬の湯気を思わせる、丸くてやさしい酸味。", "A soft, round tang like winter steam."),
        s(3, "グレープフルーツ", "Grapefruit", "ほろ苦くて、夏の朝のように軽い。", "Bitter and light as a summer morning."),
        s(4, "ライム", "Lime", "切りたての緑の皮。きりっと短く香る。", "Freshly cut green peel, sharp and brief."),
        s(5, "マンダリン", "Mandarin", "甘い皮をむいた指先の香り。", "Sweet peel lingering on your fingertips."),
        // 花
        s(6, "ローズ", "Rose", "香水の女王。重ねるほど深くなる花びら。", "Queen of perfume, deeper with every layer."),
        s(7, "ピオニー", "Peony", "ふんわり大きな花。みずみずしく甘い。", "A big, fluffy bloom, dewy and sweet."),
        s(8, "桜", "Cherry Blossom", "かすかで、すぐ消える春の花の香り。", "A faint spring bloom that fades too soon."),
        s(9, "ゼラニウム", "Geranium", "ばらに似て、少し葉っぱの青さがある。", "Rose-like, with a green leafy edge."),
        s(10, "マグノリア", "Magnolia", "白くて大きい花の、クリームのような甘さ。", "Creamy sweetness of a large white bloom."),
        s(11, "椿", "Camellia", "冬に咲く、静かで品のある香り。", "A quiet, graceful winter flower."),
        // すみれ色
        s(12, "ラベンダー", "Lavender", "眠る前の枕に。落ち着く草花の香り。", "For your pillow at night. Calm and herbal."),
        s(13, "スミレ", "Violet", "粉っぽくて、昔の口紅のような甘さ。", "Powdery and sweet, like vintage lipstick."),
        s(14, "アイリス", "Iris", "根から取る、ひんやりした高貴な香り。", "Cool and noble, taken from the root."),
        s(15, "ライラック", "Lilac", "五月の庭。軽くて明るい紫の花。", "A May garden, light and lilac-bright."),
        s(16, "ヘリオトロープ", "Heliotrope", "アーモンドのような、やわらかい甘さ。", "Soft sweetness with a hint of almond."),
        s(17, "藤", "Wisteria", "垂れる花房の、ほのかな蜜の香り。", "Faint nectar from hanging blossoms."),
        // 緑
        s(18, "ミント", "Mint", "すっと涼しい風が通る、冷たい緑。", "A cool green breeze, crisp and clean."),
        s(19, "バジル", "Basil", "台所の窓辺の、少しスパイシーな葉。", "Spicy leaves from the kitchen window."),
        s(20, "緑茶", "Green Tea", "湯気の立つ茶葉。静かで、少し渋い。", "Steaming tea leaves, quiet and gently bitter."),
        s(21, "ローズマリー", "Rosemary", "地中海の丘に生える、強くて清い草。", "A strong, clean herb from seaside hills."),
        s(22, "イチジクの葉", "Fig Leaf", "青い葉とミルクのような実の香り。", "Green leaves and milky fruit."),
        s(23, "青竹", "Bamboo", "割ったばかりの竹の、澄んだ水の香り。", "Clear, watery scent of freshly split bamboo."),
        // 木
        s(24, "白檀", "Sandalwood", "なめらかで長く残る、ラストの定番。", "Smooth and lasting, a classic base note."),
        s(25, "シダー", "Cedar", "鉛筆を削ったときの、乾いた木の香り。", "Dry wood, like a freshly sharpened pencil."),
        s(26, "ベチバー", "Vetiver", "雨のあとの土と根。少しけむい。", "Earth and roots after rain, a little smoky."),
        s(27, "パチュリ", "Patchouli", "深い森の土。重ねると全体を支える。", "Deep forest soil that holds a blend together."),
        s(28, "ヒノキ", "Hinoki", "お風呂の木。すっきり明るい木の香り。", "Bath-house wood, clean and bright."),
        s(29, "オークモス", "Oakmoss", "木の幹に生える苔。しっとり暗い緑。", "Moss on old bark, damp and dark green."),
        // 甘い
        s(30, "バニラ", "Vanilla", "だれにでも好かれる、あたたかい甘さ。", "Warm sweetness everyone loves."),
        s(31, "アンバー", "Amber", "夕方の光のような、まるい樹脂の香り。", "Round resin, like late-afternoon light."),
        s(32, "トンカ豆", "Tonka Bean", "干し草とアーモンド。こっくり甘い。", "Hay and almond, rich and sweet."),
        s(33, "ハチミツ", "Honey", "とろりと重い、花の蜜の甘さ。", "Thick, golden sweetness of nectar."),
        s(34, "シナモン", "Cinnamon", "焼き菓子の湯気。ぴりっと温かい。", "Steam off a pastry, warm with a little bite."),
        s(35, "キャラメル", "Caramel", "焦がした砂糖。少しほろ苦い。", "Burnt sugar with a bitter edge."),
        // 水
        s(36, "海風", "Sea Breeze", "窓を開けた朝の海辺。塩と光。", "A seaside morning: salt and light."),
        s(37, "雨上がり", "After Rain", "ぬれた石畳と、すき通った空気。", "Wet stones and see-through air."),
        s(38, "白い綿", "Clean Cotton", "干したてのシャツ。清潔でやさしい。", "A freshly dried shirt, clean and kind."),
        s(39, "睡蓮", "Water Lily", "池に浮かぶ花。水の上の淡い甘さ。", "A pale sweetness floating on a pond."),
        s(40, "氷", "Frost", "冷たいグラスの縁。きんと澄んでいる。", "The rim of an icy glass, crystal clear."),
        s(41, "霧", "Mist", "朝の霧の、ぼんやりした湿り気。", "The hazy damp of morning fog."),
        // 実
        s(42, "カシス", "Blackcurrant", "甘ずっぱい黒い実。少し青い葉も。", "Tart dark berries with a hint of leaf."),
        s(43, "ラズベリー", "Raspberry", "つぶすと香る、赤くて明るい実。", "Bright red fruit, crushed and fragrant."),
        s(44, "ザクロ", "Pomegranate", "宝石のような粒。きゅっと酸っぱい。", "Jewel-like seeds, tight and tart."),
        s(45, "いちご", "Strawberry", "摘んだばかりの、甘くて青い実。", "Just-picked berries, sweet and green."),
        s(46, "ピンクペッパー", "Pink Pepper", "はじけるようにぴりっと明るい。", "A bright, popping prickle."),
        s(47, "ルバーブ", "Rhubarb", "すっぱい茎。シャキッとした赤。", "Sour stalks with a crisp red bite."),
    ]

    static let regulars: [Regular] = [
        Regular(id: 0, ja: "ミナ", en: "Mina", roleJa: "花屋", roleEn: "Florist",
                askJa: "お店に来るお客さんが、ふっと笑うような香りを。", askEn: "Something that makes my shop's customers smile.",
                storyJa: ["朝いちばんに市場で花を選ぶのが好き。", "本当は花粉が少し苦手。だから香水で花を持ち歩くの。", "いつか、あなたの香水を店先に置かせてね。"],
                storyEn: ["I love picking flowers at the dawn market.", "Truth is, pollen makes me sneeze. Perfume lets me carry flowers anyway.", "Someday, let me sell your perfume in my shop."]),
        Regular(id: 1, ja: "ソウ", en: "Sou", roleJa: "郵便配達", roleEn: "Mail carrier",
                askJa: "坂道を走っても、さわやかなままの香りを。", askEn: "Something that stays fresh up and down every hill.",
                storyJa: ["一日に 300 軒まわる。足は丈夫だよ。", "手紙を渡すと、香りでだれの家か分かるようになった。", "この香りを付けてから、犬にほえられなくなったんだ。"],
                storyEn: ["Three hundred houses a day. My legs are strong.", "I can tell whose house it is by the scent of their letters now.", "Since I started wearing this, the dogs don't bark at me."]),
        Regular(id: 2, ja: "ルカ", en: "Luca", roleJa: "バイオリン弾き", roleEn: "Violinist",
                askJa: "舞台の灯りの下で、静かに広がる香りを。", askEn: "Something that blooms quietly under stage lights.",
                storyJa: ["演奏の前は、松やにの香りで落ち着くんだ。", "最初の舞台では、弓がふるえて音が出なかった。", "次の演奏会、いちばん前の席を取っておくよ。"],
                storyEn: ["Before I play, the smell of rosin calms me.", "At my first concert, my bow shook so hard I couldn't play a note.", "I'll save you a front-row seat at my next concert."]),
        Regular(id: 3, ja: "ハナエ", en: "Hanae", roleJa: "おばあさん", roleEn: "Grandmother",
                askJa: "若いころに付けていた香りに、近いものを。", askEn: "Something close to what I wore when I was young.",
                storyJa: ["夫と初めて会った日、雨が降っていたの。", "その日の香水の瓶、まだ引き出しにあるのよ。空っぽだけど。", "あなたの瓶を、孫にも見せたの。喜んでたわ。"],
                storyEn: ["It was raining the day I met my husband.", "The bottle I wore that day is still in my drawer. Empty, but still there.", "I showed your bottle to my grandkids. They loved it."]),
        Regular(id: 4, ja: "ケイ", en: "Kei", roleJa: "パン屋", roleEn: "Baker",
                askJa: "パンの匂いに負けない、でもけんかしない香りを。", askEn: "Something that stands up to bread but doesn't fight it.",
                storyJa: ["朝の 4 時から生地をこねている。", "店の名前は、亡くなった父が付けた。", "新しいパンに、あなたの香水の名前を付けてもいいかな。"],
                storyEn: ["I've been kneading dough since 4 a.m.", "My late father named the bakery.", "Mind if I name a new loaf after your perfume?"]),
        Regular(id: 5, ja: "ノア", en: "Noa", roleJa: "学生", roleEn: "Student",
                askJa: "試験の日に、背中を押してくれる香りを。", askEn: "Something to give me courage on exam day.",
                storyJa: ["初めて自分のお金で香水を買いに来ました。", "合格したら、星を見る旅に出るつもりです。", "受かりました！ あの香りのおかげかも。"],
                storyEn: ["This is my first perfume bought with my own money.", "If I pass, I'm going on a stargazing trip.", "I passed! Maybe it was the perfume."]),
        Regular(id: 6, ja: "リオ", en: "Rio", roleJa: "船乗り", roleEn: "Sailor",
                askJa: "陸に上がった日に付ける、とっておきの香りを。", askEn: "Something special for my first day back on land.",
                storyJa: ["海の上では、香りはすぐ潮に消える。", "港に着くたび、この店の窓の光を探すんだ。", "次の航海には、小さな瓶をお守りに持っていくよ。"],
                storyEn: ["At sea, every scent vanishes into the salt.", "Each time we dock, I look for the light in your window.", "I'll take a tiny bottle on my next voyage, for luck."]),
        Regular(id: 7, ja: "アヤメ", en: "Ayame", roleJa: "画家", roleEn: "Painter",
                askJa: "絵の具の色みたいに、層が見える香りを。", askEn: "Something with layers you can almost see, like paint.",
                storyJa: ["色を重ねるのも、香りを重ねるのも似ているね。", "濁った色はもとに戻らない。だから最初の一筆がこわい。", "あなたの瓶を描いたの。展覧会に出すよ。"],
                storyEn: ["Layering color and layering scent feel alike.", "Muddy colors never come back. That's why the first stroke scares me.", "I painted your bottles. It's going in my exhibition."]),
        Regular(id: 8, ja: "トキ", en: "Toki", roleJa: "時計職人", roleEn: "Clockmaker",
                askJa: "時間がたつほど表情が変わる香りを。", askEn: "Something that changes as the hours pass.",
                storyJa: ["香水も時計も、順番がすべてだ。", "トップは数分、ミドルは数時間、ラストは一日。秒針と同じさ。", "あなたの手は速いね。時計職人に向いてるよ。"],
                storyEn: ["Perfume and clocks: order is everything.", "Top lasts minutes, middle hours, base all day. Like the hands of a clock.", "You have quick hands. You'd make a fine clockmaker."]),
        Regular(id: 9, ja: "サラ", en: "Sara", roleJa: "図書館員", roleEn: "Librarian",
                askJa: "古い本のページをめくるような、静かな香りを。", askEn: "Something quiet, like turning the page of an old book.",
                storyJa: ["本の匂いが好きで、この仕事を選んだの。", "香りの本を全部読んだけど、作るのは別のことね。", "あなたの香りのことを、本に書いてもいい？"],
                storyEn: ["I chose this job because I love the smell of books.", "I've read every book about scent, but making one is another thing.", "May I write about your perfumes in a book?"]),
        Regular(id: 10, ja: "ジン", en: "Jin", roleJa: "料理人", roleEn: "Chef",
                askJa: "料理の邪魔をしない、でも覚えてもらえる香りを。", askEn: "Something memorable that won't get in the way of food.",
                storyJa: ["鼻が仕事道具だから、香水は控えめにしてる。", "味の八割は香りなんだ。知ってた？", "あなたの組み合わせで、新しいデザートを考えたよ。"],
                storyEn: ["My nose is my tool, so I keep perfume subtle.", "Eighty percent of flavor is smell. Did you know?", "I made a new dessert from one of your blends."]),
        Regular(id: 11, ja: "ユキ", en: "Yuki", roleJa: "ダンサー", roleEn: "Dancer",
                askJa: "回るたびに、ふわっと香りが舞うものを。", askEn: "Something that swirls up every time I spin.",
                storyJa: ["舞台の袖で、深呼吸してから出ていくの。", "けがをして半年踊れなかった。今は戻ってこられた。", "次の公演のポスターに、あなたの瓶を入れたいな。"],
                storyEn: ["I take a deep breath in the wings before going on.", "An injury kept me off stage for six months. Now I'm back.", "I'd love your bottle on the poster for my next show."]),
    ]

    /// 香水の名前の後ろ半分
    static let titles: [(String, String)] = [
        ("午後の光", "Afternoon Light"), ("窓辺の約束", "Window Promise"), ("白いリボン", "White Ribbon"),
        ("夜明けの手紙", "Dawn Letter"), ("ガラスの庭", "Glass Garden"), ("やわらかな雨", "Soft Rain"),
        ("はじまりの朝", "First Morning"), ("遠い港", "Far Harbor"), ("星のしずく", "Starlight Drop"),
        ("小さな旅", "Little Journey"), ("静かな部屋", "Quiet Room"), ("ひだまり", "Sunny Spot"),
    ]

    static func scent(_ id: Int) -> Scent { scents[max(0, min(scents.count - 1, id))] }

    /// 香水の名前（トップの香り＋名前）
    static func perfumeName(order: [Int], seed: UInt64) -> String {
        let t = titles[Int(seed % UInt64(titles.count))]
        let top = scent(order.last ?? 0).name
        return Lang.isJapanese ? "\(top)の\(t.0)" : "\(top) \(t.1)"
    }
}

/// 1 日のお客（日付から決まる。だれでも同じ日は同じ注文）
struct Customer: Hashable, Codable, Sendable {
    var regular: Int
    var seed: UInt64
    var scents: [Int]
    var tutorial: Bool = false
}

enum DayPlan {
    /// お客ごとの香りの数（だんだん難しく）
    static let sizes = [5, 5, 6, 6, 7]
    static let customersPerDay = sizes.count

    static func customers(seed: UInt64, pro: Bool = false) -> [Customer] {
        var rng = SeededRandom(seed: seed)
        let regs = Array(Catalog.regulars.indices.shuffled(using: &rng).prefix(customersPerDay))
        return sizes.enumerated().map { i, k in
            Customer(regular: regs[i], seed: rng.next(), scents: pickScents(k, rng: &rng, pro: pro))
        }
    }

    /// 違う系統から k 種
    static func pickScents(_ k: Int, rng: inout SeededRandom, pro: Bool) -> [Int] {
        let fams = Array(Catalog.families.indices.shuffled(using: &rng).prefix(k))
        return fams.map { f in f * 6 + Int(rng.next() % UInt64(pro ? 6 : 3)) }
    }

    /// はじめてのお客（白檀 → ローズ → レモン。最短 10 手の手で作った問題）
    static let tutorialCustomer = Customer(regular: 3, seed: 1, scents: [24, 6, 0], tutorial: true)

    static func puzzle(for c: Customer) -> Puzzle {
        c.tutorial ? Puzzle.tutorial(scents: c.scents) : Puzzle.generate(seed: c.seed, scents: c.scents)
    }
}
