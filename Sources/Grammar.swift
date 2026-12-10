import Foundation

/// 一条词形变化，例如 ("过去式", "ran")
struct WordForm: Identifiable {
    let id = UUID()
    let label: String
    let value: String
}

/// 依据词性与拼写规则推导词形变化，并给出用法标签
enum Grammar {

    private static let vowels: Set<Character> = ["a", "e", "i", "o", "u"]

    // MARK: - 不规则动词（原形: 过去式, 过去分词）

    private static let irrVerb: [String: (String, String)] = [
        "be": ("was", "been"), "have": ("had", "had"), "do": ("did", "done"),
        "go": ("went", "gone"), "say": ("said", "said"), "make": ("made", "made"),
        "take": ("took", "taken"), "come": ("came", "come"), "see": ("saw", "seen"),
        "know": ("knew", "known"), "get": ("got", "got"), "give": ("gave", "given"),
        "find": ("found", "found"), "think": ("thought", "thought"), "tell": ("told", "told"),
        "become": ("became", "become"), "show": ("showed", "shown"), "leave": ("left", "left"),
        "feel": ("felt", "felt"), "put": ("put", "put"), "bring": ("brought", "brought"),
        "begin": ("began", "begun"), "keep": ("kept", "kept"), "hold": ("held", "held"),
        "write": ("wrote", "written"), "stand": ("stood", "stood"), "hear": ("heard", "heard"),
        "let": ("let", "let"), "mean": ("meant", "meant"), "set": ("set", "set"),
        "meet": ("met", "met"), "run": ("ran", "run"), "pay": ("paid", "paid"),
        "sit": ("sat", "sat"), "speak": ("spoke", "spoken"), "lead": ("led", "led"),
        "read": ("read", "read"), "grow": ("grew", "grown"), "lose": ("lost", "lost"),
        "fall": ("fell", "fallen"), "send": ("sent", "sent"), "build": ("built", "built"),
        "understand": ("understood", "understood"), "draw": ("drew", "drawn"),
        "break": ("broke", "broken"), "spend": ("spent", "spent"), "cut": ("cut", "cut"),
        "rise": ("rose", "risen"), "drive": ("drove", "driven"), "buy": ("bought", "bought"),
        "wear": ("wore", "worn"), "choose": ("chose", "chosen"), "eat": ("ate", "eaten"),
        "drink": ("drank", "drunk"), "swim": ("swam", "swum"), "sing": ("sang", "sung"),
        "teach": ("taught", "taught"), "catch": ("caught", "caught"),
        "fight": ("fought", "fought"), "seek": ("sought", "sought"), "sell": ("sold", "sold"),
        "win": ("won", "won"), "forget": ("forgot", "forgotten"), "fly": ("flew", "flown"),
        "throw": ("threw", "thrown"), "sleep": ("slept", "slept"), "wake": ("woke", "woken"),
        "shake": ("shook", "shaken"), "steal": ("stole", "stolen"), "hide": ("hid", "hidden"),
        "bite": ("bit", "bitten"), "feed": ("fed", "fed"), "hang": ("hung", "hung"),
        "hurt": ("hurt", "hurt"), "hit": ("hit", "hit"), "cost": ("cost", "cost"),
        "shoot": ("shot", "shot"), "shut": ("shut", "shut"), "spread": ("spread", "spread"),
        "stick": ("stuck", "stuck"), "strike": ("struck", "struck"),
        "sweep": ("swept", "swept"), "weep": ("wept", "wept"),
        "bend": ("bent", "bent"), "lend": ("lent", "lent"), "dig": ("dug", "dug"),
        "freeze": ("froze", "frozen"), "forbid": ("forbade", "forbidden"),
        "arise": ("arose", "arisen"), "awake": ("awoke", "awoken"),
        "bear": ("bore", "borne"), "beat": ("beat", "beaten"), "blow": ("blew", "blown"),
        "breed": ("bred", "bred"), "cast": ("cast", "cast"), "deal": ("dealt", "dealt"),
        "flee": ("fled", "fled"), "light": ("lit", "lit"), "mistake": ("mistook", "mistaken"),
        "overcome": ("overcame", "overcome"), "quit": ("quit", "quit"),
        "ride": ("rode", "ridden"), "ring": ("rang", "rung"), "sink": ("sank", "sunk"),
        "slide": ("slid", "slid"), "spring": ("sprang", "sprung"),
        "swear": ("swore", "sworn"), "tear": ("tore", "torn"),
        "wind": ("wound", "wound"), "withdraw": ("withdrew", "withdrawn"),
        "upset": ("upset", "upset"), "rebuild": ("rebuilt", "rebuilt"),
        "oversee": ("oversaw", "overseen"), "undergo": ("underwent", "undergone"),
    ]

    // MARK: - 不规则复数

    private static let irrPlural: [String: String] = [
        "man": "men", "woman": "women", "child": "children", "person": "people",
        "foot": "feet", "tooth": "teeth", "goose": "geese", "mouse": "mice",
        "ox": "oxen", "sheep": "sheep", "fish": "fish", "deer": "deer",
        "series": "series", "species": "species", "means": "means",
        "crisis": "crises", "analysis": "analyses", "basis": "bases",
        "thesis": "theses", "hypothesis": "hypotheses", "phenomenon": "phenomena",
        "criterion": "criteria", "datum": "data", "medium": "media",
        "index": "indices", "leaf": "leaves", "knife": "knives", "wife": "wives",
        "life": "lives", "shelf": "shelves", "wolf": "wolves", "half": "halves",
        "thief": "thieves", "potato": "potatoes", "tomato": "tomatoes",
        "hero": "heroes", "echo": "echoes", "photo": "photos", "piano": "pianos",
        "video": "videos", "radio": "radios", "zoo": "zoos", "roof": "roofs",
        "chief": "chiefs", "belief": "beliefs", "proof": "proofs",
    ]

    // MARK: - 不规则比较级

    private static let irrComp: [String: (String, String)] = [
        "good": ("better", "best"), "well": ("better", "best"),
        "bad": ("worse", "worst"), "ill": ("worse", "worst"),
        "far": ("farther", "farthest"), "little": ("less", "least"),
        "many": ("more", "most"), "much": ("more", "most"),
    ]

    // MARK: - 不可数名词

    private static let uncountables: Set<String> = [
        "information", "advice", "furniture", "equipment", "luggage", "baggage",
        "news", "money", "homework", "research", "knowledge", "progress",
        "weather", "traffic", "music", "bread", "water", "rice", "milk",
        "coffee", "tea", "paper", "work", "experience", "evidence", "feedback",
        "software", "hardware", "vocabulary", "grammar", "electricity",
        "pollution", "rubbish", "garbage", "clothing", "machinery",
        "transport", "transportation", "accommodation", "scenery", "luggage",
        "homework", "housework", "cash", "health", "education", "training",
    ]

    // MARK: - 拼写工具

    private static func vowelGroups(_ s0: String) -> Int {
        var s = s0.lowercased()
        // 词尾不发音的 e 不算一个音节（large、make、nice）
        if s.count > 3 && s.hasSuffix("e") && !s.hasSuffix("ee") && !s.hasSuffix("ie") {
            s.removeLast()
        }
        var n = 0
        var prev = false
        for ch in s {
            let isV = vowels.contains(ch)
            if isV && !prev { n += 1 }
            prev = isV
        }
        return max(n, 1)
    }

    /// 重音落在最后一个音节，虽然有两个音节也要双写（begin → beginning）
    private static let doubleVerbs: Set<String> = [
        "begin", "prefer", "refer", "occur", "admit", "commit", "permit",
        "regret", "control", "patrol", "transfer", "upset", "equip",
        "compel", "expel", "rebel", "submit", "transmit", "omit", "propel",
        "recur", "repel", "confer", "deter", "incur", "infer", "concur",
        "acquit", "allot", "embed", "abet",
    ]

    /// 单音节 + 辅音结尾 + 前面是单元音，才需要双写（run → running）
    private static func needsDoubling(_ s: String) -> Bool {
        if doubleVerbs.contains(s.lowercased()) { return true }
        let c = Array(s.lowercased())
        guard c.count >= 3, vowelGroups(s) == 1 else { return false }
        let last = c[c.count - 1]
        let mid = c[c.count - 2]
        let first = c[c.count - 3]
        if "wxy".contains(last) { return false }
        if vowels.contains(last) { return false }
        if !vowels.contains(mid) { return false }
        return !vowels.contains(first)
    }

    // MARK: - 变位规则

    static func thirdPerson(_ base: String) -> String {
        switch base {
        case "be": return "is"
        case "have": return "has"
        case "do": return "does"
        case "go": return "goes"
        default: break
        }
        if base.hasSuffix("s") || base.hasSuffix("x") || base.hasSuffix("z")
            || base.hasSuffix("ch") || base.hasSuffix("sh") || base.hasSuffix("o") {
            return base + "es"
        }
        if base.hasSuffix("y") {
            let c = Array(base)
            if c.count >= 2 && !vowels.contains(c[c.count - 2]) {
                return String(base.dropLast()) + "ies"
            }
        }
        return base + "s"
    }

    static func presentParticiple(_ base: String) -> String {
        if base.hasSuffix("ie") { return String(base.dropLast(2)) + "ying" }
        if base.hasSuffix("ee") || base.hasSuffix("ye") || base.hasSuffix("oe") {
            return base + "ing"
        }
        if base.hasSuffix("e") { return String(base.dropLast()) + "ing" }
        if needsDoubling(base) { return base + String(base.suffix(1)) + "ing" }
        return base + "ing"
    }

    static func regularPast(_ base: String) -> String {
        if base.hasSuffix("e") { return base + "d" }
        if base.hasSuffix("y") {
            let c = Array(base)
            if c.count >= 2 && !vowels.contains(c[c.count - 2]) {
                return String(base.dropLast()) + "ied"
            }
        }
        if needsDoubling(base) { return base + String(base.suffix(1)) + "ed" }
        return base + "ed"
    }

    static func plural(_ base: String) -> String {
        if let irr = irrPlural[base] { return irr }
        if base.hasSuffix("s") || base.hasSuffix("x") || base.hasSuffix("z")
            || base.hasSuffix("ch") || base.hasSuffix("sh") {
            return base + "es"
        }
        if base.hasSuffix("y") {
            let c = Array(base)
            if c.count >= 2 && !vowels.contains(c[c.count - 2]) {
                return String(base.dropLast()) + "ies"
            }
        }
        return base + "s"
    }

    static func comparatives(_ base: String) -> (String, String)? {
        if let irr = irrComp[base] { return irr }
        if base.hasSuffix("er") || base.hasSuffix("est") { return nil }
        let syl = vowelGroups(base)
        // 单音节，或以 y / le / ow / er / ure 结尾的双音节，加 -er / -est
        let twoOK = syl == 2 && (base.hasSuffix("y") || base.hasSuffix("le")
                                 || base.hasSuffix("ow") || base.hasSuffix("er")
                                 || base.hasSuffix("ure"))
        guard syl == 1 || twoOK else { return ("more " + base, "most " + base) }
        var stem = base
        if base.hasSuffix("y") {
            let c = Array(base)
            if c.count >= 2 && !vowels.contains(c[c.count - 2]) {
                stem = String(base.dropLast()) + "i"
            }
        } else if base.hasSuffix("e") {
            stem = String(base.dropLast())
        } else if needsDoubling(base) {
            stem = base + String(base.suffix(1))
        }
        return (stem + "er", stem + "est")
    }

    // MARK: - 对外接口

    static func posSet(_ w: Word) -> Set<String> {
        Set(w.zh.map { $0.p.trimmingCharacters(in: CharacterSet(charactersIn: " .")) })
    }

    static func isUncountable(_ w: Word) -> Bool {
        let base = w.w.lowercased()
        if uncountables.contains(base) { return true }
        return (w.tip).contains("不可数")
    }

    /// 用法标签，例如「不可数」「复数同形」
    static func tags(for w: Word) -> [String] {
        let base = w.w.lowercased()
        let ps = posSet(w)
        var out: [String] = []
        if ps.contains("n") && isUncountable(w) {
            out.append("不可数")
        }
        if ps.contains("n"), let irr = irrPlural[base], irr == base {
            out.append("单复数同形")
        }
        if base.contains(" ") {
            out.append("短语")
        }
        return out
    }

    /// 词形变化列表
    static func forms(for w: Word) -> [WordForm] {
        let base = w.w.lowercased()
        // 短语、带连字符、多词的不做变位
        if base.contains(" ") || base.contains("-") { return [] }

        let ps = posSet(w)
        var out: [WordForm] = []

        if ps.contains("v") {
            out.append(WordForm(label: "第三人称单数", value: thirdPerson(base)))
            out.append(WordForm(label: "现在分词", value: presentParticiple(base)))
            if let irr = irrVerb[base] {
                out.append(WordForm(label: "过去式", value: irr.0))
                out.append(WordForm(label: "过去分词", value: irr.1))
            } else {
                let p = regularPast(base)
                out.append(WordForm(label: "过去式", value: p))
                out.append(WordForm(label: "过去分词", value: p))
            }
        }

        if ps.contains("n") && !isUncountable(w) {
            out.append(WordForm(label: "复数", value: plural(base)))
        }

        if ps.contains("adj"), let (c, s) = comparatives(base) {
            out.append(WordForm(label: "比较级", value: c))
            out.append(WordForm(label: "最高级", value: s))
        }

        return out
    }
}
