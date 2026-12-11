import Foundation

// MARK: - 确定性随机（同一天出的题永远一样）

enum WSeed {
    static func fnv(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 {
            h ^= UInt64(b)
            h = h &* 0x0000_0100_0000_01b3
        }
        return h
    }
}

struct WRng {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func upTo(_ n: Int) -> Int {
        guard n > 0 else { return 0 }
        return Int(next() % UInt64(n))
    }

    mutating func shuffle<T>(_ a: [T]) -> [T] {
        var x = a
        guard x.count > 1 else { return x }
        for i in stride(from: x.count - 1, to: 0, by: -1) {
            let j = upTo(i + 1)
            if i != j { x.swapAt(i, j) }
        }
        return x
    }
}

// MARK: - 题目

struct WritingTask: Codable, Hashable {
    var day: String
    var templateId: String
    var title: String        // 中文情境
    var taskEN: String       // 英文任务说明
    var topic: String
    var targets: [String]    // 目标词的 id
    var targetWords: [String] // 目标词本身（存下来，历史记录不依赖词库）
    var targetPos: [String]  // 词性标注
    var targetZh: [String]   // 中文释义（提示用）
    var minWords: Int
    var topicKeys: [String]
    var starters: [String]
}

struct WritingEntry: Codable, Identifiable {
    var id: String { day }
    var day: String
    var at: Date
    var text: String
    var best: Int
    var attempts: Int
    var task: WritingTask
}

// MARK: - 题库

struct WTemplate {
    let id: String
    let topic: String
    let title: String
    let taskEN: String
    let keys: [String]
    let starters: [String]
    let minWords: Int
}

enum WritingDesk {

    static let templates: [WTemplate] = [
        WTemplate(id: "edu-1", topic: "education",
                  title: "想想你平时是怎么学英语的，把过程写清楚。",
                  taskEN: "Describe how you study English. What do you do every day, and what helps you most?",
                  keys: ["study", "learn", "english", "practice", "review", "word", "class", "read"],
                  starters: ["Every day I ...", "The most useful way for me is ...", "I find it hard to ..., so I ..."],
                  minWords: 60),
        WTemplate(id: "work-1", topic: "work",
                  title: "说说你现在的工作，或者你想要的工作是什么样的。",
                  taskEN: "Describe your job or the job you want. What do you do, and what do you like about it?",
                  keys: ["work", "job", "office", "team", "money", "company", "boss"],
                  starters: ["I work as ...", "What I like most about it is ...", "One thing I would change is ..."],
                  minWords: 60),
        WTemplate(id: "daily-1", topic: "daily",
                  title: "描述你普通的一天，从早到晚。",
                  taskEN: "Write about one ordinary day of yours, from morning to night.",
                  keys: ["morning", "day", "home", "evening", "night", "eat", "work", "sleep"],
                  starters: ["I usually get up at ...", "After that, I ...", "By the time I go to bed, ..."],
                  minWords: 60),
        WTemplate(id: "health-1", topic: "health",
                  title: "你为身体健康做过哪些事？哪个真有效果？",
                  taskEN: "What do you do to stay healthy? Say what works and what does not.",
                  keys: ["health", "exercise", "sleep", "food", "doctor", "tired", "body"],
                  starters: ["I try to ...", "It makes a real difference because ...", "I gave up ... because ..."],
                  minWords: 60),
        WTemplate(id: "tech-1", topic: "technology",
                  title: "手机对你来说是帮手还是干扰？说说你的看法。",
                  taskEN: "Is your phone a helper or a problem in your life? Give your opinion.",
                  keys: ["phone", "computer", "app", "internet", "time", "use"],
                  starters: ["On one hand ... On the other hand ...", "I use it mainly for ...", "In my opinion, ..."],
                  minWords: 60),
        WTemplate(id: "travel-1", topic: "travel",
                  title: "写一次你记得最清楚的出行，去了哪、发生了什么。",
                  taskEN: "Describe a trip you remember well. Where did you go, and what happened?",
                  keys: ["travel", "trip", "city", "train", "hotel", "go", "see"],
                  starters: ["Last year I went to ...", "The first thing I noticed was ...", "What I remember most is ..."],
                  minWords: 60),
        WTemplate(id: "food-1", topic: "food",
                  title: "描述你最喜欢的一顿饭，是什么、为什么喜欢。",
                  taskEN: "Describe your favourite meal. What is it, and why do you like it?",
                  keys: ["food", "eat", "cook", "restaurant", "taste", "meal", "delicious"],
                  starters: ["My favourite meal is ...", "It tastes ...", "I like it because ..."],
                  minWords: 60),
        WTemplate(id: "emo-1", topic: "emotion",
                  title: "写最近一次让你开心或者难过的事。",
                  taskEN: "Write about a recent moment that made you happy or sad.",
                  keys: ["feel", "happy", "sad", "angry", "afraid", "because", "friend"],
                  starters: ["A few days ago, ...", "At first I felt ..., but then ...", "It taught me that ..."],
                  minWords: 60),
        WTemplate(id: "think-1", topic: "thinking",
                  title: "你怎么做决定？举一个自己的例子。",
                  taskEN: "How do you make a decision? Give one example from your own life.",
                  keys: ["think", "decide", "choose", "idea", "reason", "maybe"],
                  starters: ["When I have to choose, I first ...", "For example, ...", "Looking back, I think ..."],
                  minWords: 60),
        WTemplate(id: "soc-1", topic: "society",
                  title: "你身边这几年有什么变化让你印象最深？",
                  taskEN: "What change have you noticed around you? Say what you think about it.",
                  keys: ["people", "city", "change", "life", "community", "young"],
                  starters: ["In recent years, ...", "I have noticed that ...", "I am not sure if this is good, because ..."],
                  minWords: 70),
        WTemplate(id: "biz-1", topic: "business",
                  title: "如果你开一家小店，会卖什么？为什么？",
                  taskEN: "If you opened a small shop, what would you sell and why?",
                  keys: ["shop", "sell", "buy", "money", "customer", "price"],
                  starters: ["I would open ...", "The reason is simple: ...", "I think customers would ..."],
                  minWords: 60),
        WTemplate(id: "env-1", topic: "environment",
                  title: "你为环境做过的一件小事，或者你打算做的事。",
                  taskEN: "What small thing do you do for the environment? Describe it.",
                  keys: ["environment", "waste", "water", "clean", "air", "recycle"],
                  starters: ["One thing I always do is ...", "It is not difficult, but ...", "If everyone did this, ..."],
                  minWords: 60),
        WTemplate(id: "nat-1", topic: "nature",
                  title: "你最喜欢的季节，以及它给你什么感觉。",
                  taskEN: "Which season do you like best? Describe it and how it makes you feel.",
                  keys: ["season", "weather", "sun", "rain", "cold", "warm", "tree"],
                  starters: ["My favourite season is ...", "In that season, ...", "It makes me feel ..."],
                  minWords: 60),
        WTemplate(id: "cul-1", topic: "culture",
                  title: "介绍一个你们当地的习惯或者节日。",
                  taskEN: "Describe a local custom or festival. What do people do?",
                  keys: ["culture", "tradition", "family", "festival", "eat", "people"],
                  starters: ["In my hometown, ...", "People usually ...", "For me, the best part is ..."],
                  minWords: 60),
        WTemplate(id: "sport-1", topic: "sport",
                  title: "说说你喜欢的运动，或者你为什么不爱运动。",
                  taskEN: "Write about a sport you like, or explain why you do not like sports.",
                  keys: ["sport", "play", "run", "team", "game", "tired", "body"],
                  starters: ["I started ... when I was ...", "What I enjoy about it is ...", "The hard part is ..."],
                  minWords: 60),
        WTemplate(id: "media-1", topic: "media",
                  title: "你平时看什么？说一部最近看过的作品。",
                  taskEN: "What do you watch or read? Talk about one thing you saw recently.",
                  keys: ["watch", "read", "film", "story", "news", "screen"],
                  starters: ["Recently I watched ...", "The story is about ...", "What surprised me was ..."],
                  minWords: 60),
        WTemplate(id: "art-1", topic: "art",
                  title: "音乐或者画对你重要吗？为什么？",
                  taskEN: "Is music or art important to you? Explain why or why not.",
                  keys: ["music", "art", "song", "paint", "beautiful", "feel"],
                  starters: ["For me, music is ...", "I listen to ... when I ...", "It matters because ..."],
                  minWords: 60),
        WTemplate(id: "sci-1", topic: "science",
                  title: "讲一个你好奇的现象，以及你的猜测。",
                  taskEN: "Describe something you are curious about. What do you guess is the reason?",
                  keys: ["science", "why", "how", "reason", "research", "think"],
                  starters: ["I have always wondered why ...", "My guess is that ...", "I would like to find out ..."],
                  minWords: 70),
        WTemplate(id: "law-1", topic: "law",
                  title: "你觉得哪条规矩最该被遵守？为什么？",
                  taskEN: "Which rule do you think people should follow most? Say why.",
                  keys: ["rule", "law", "right", "police", "people", "should"],
                  starters: ["The rule I care about most is ...", "Without it, ...", "That is why I think ..."],
                  minWords: 60),
        WTemplate(id: "gen-1", topic: "general",
                  title: "给刚开始学英语的人一条建议。",
                  taskEN: "Give one piece of advice to someone who just started learning English.",
                  keys: ["advice", "start", "learn", "practice", "easy", "hard"],
                  starters: ["If I could tell a beginner one thing, it would be ...", "In the beginning, ...", "After a few months, ..."],
                  minWords: 50),
        WTemplate(id: "gen-2", topic: "general",
                  title: "写一件你最近做成的小事，以及它为什么让你高兴。",
                  taskEN: "Write about something small you finished recently, and why it made you happy.",
                  keys: ["finish", "happy", "try", "hard", "time", "because"],
                  starters: ["Last week I finally ...", "It took me ...", "I felt proud because ..."],
                  minWords: 50),
        WTemplate(id: "gen-3", topic: "general",
                  title: "如果能改变你生活里的一件事，你会改什么？",
                  taskEN: "If you could change one thing in your life, what would it be and why?",
                  keys: ["change", "life", "want", "because", "better", "time"],
                  starters: ["If I could change one thing, ...", "The reason is that ...", "I believe it would ..."],
                  minWords: 60),
    ]

    // MARK: 出题

    /// 太短或者纯功能词不适合当目标词
    private static let banned: Set<String> = [
        "a", "an", "the", "of", "to", "in", "on", "at", "is", "am", "are", "was", "were",
        "be", "been", "being", "do", "does", "did", "and", "or", "but", "if", "so",
        "i", "you", "he", "she", "it", "we", "they", "me", "him", "her", "us", "them",
        "my", "your", "his", "its", "our", "their", "this", "that", "these", "those",
        "with", "for", "from", "as", "not", "no", "have", "has", "had", "will", "would",
        "can", "could", "may", "might", "shall", "should", "must", "very", "too", "also",
        "just", "only", "more", "most", "some", "any", "many", "much", "all", "one",
        "there", "here", "when", "where", "what", "who", "how", "why", "than", "then",
    ]

    static func usable(_ w: Word) -> Bool {
        let s = w.w.lowercased()
        return s.count >= 3 && !banned.contains(s) && !s.contains(" ")
    }

    /// 每天一题：同一天同一 salt 出同一道题
    static func makeTask(day: String, learned: [Word], fallback: [Word], salt: Int = 0) -> WritingTask? {
        var pool = learned.filter { usable($0) }
        if pool.count < 4 {
            let have = Set(pool.map { $0.id })
            let extra = fallback.filter { usable($0) && !have.contains($0.id) }
            pool.append(contentsOf: extra)
        }
        guard pool.count >= 3 else { return nil }

        var rng = WRng(WSeed.fnv("task-\(day)-\(salt)"))

        // 按话题分组，优先从「已学词里凑得出 2 个以上」的话题出题
        var groups: [String: [Word]] = [:]
        for w in pool {
            let k = w.tp.isEmpty ? "general" : w.tp
            groups[k, default: []].append(w)
        }
        let rich = groups.filter { $0.value.count >= 2 }.keys.sorted()
        var topic = "general"
        var picked: [Word] = []
        if !rich.isEmpty {
            topic = rich[rng.upTo(rich.count)]
            if let g = groups[topic] {
                picked = Array(rng.shuffle(g).prefix(3))
            }
        }

        // 补到 4 个词
        let pickedIDs = Set(picked.map { $0.id })
        let rest = pool.filter { !pickedIDs.contains($0.id) }
        let need = 4 - picked.count
        if need > 0 {
            picked.append(contentsOf: rng.shuffle(rest).prefix(need))
        }
        guard picked.count >= 3 else { return nil }
        picked = rng.shuffle(picked)

        // 选模板：优先同话题，没有就用通用题
        var cands = templates.filter { $0.topic == topic }
        if cands.isEmpty { cands = templates.filter { $0.topic == "general" } }
        if cands.isEmpty { cands = templates }
        let t = cands[rng.upTo(cands.count)]

        // 词数要求按词的难度小幅浮动
        let avgRank = Double(picked.map { $0.level.rank }.reduce(0, +)) / Double(picked.count)
        var minWords = t.minWords
        if avgRank >= 4 { minWords += 20 } else if avgRank <= 2 { minWords = min(minWords, 50) }

        return WritingTask(
            day: day,
            templateId: t.id,
            title: t.title,
            taskEN: t.taskEN,
            topic: topic,
            targets: picked.map { $0.id },
            targetWords: picked.map { $0.w },
            targetPos: picked.map { $0.primary?.p ?? "" },
            targetZh: picked.map { $0.primary?.z ?? "" },
            minWords: minWords,
            topicKeys: t.keys,
            starters: t.starters
        )
    }

    // MARK: 词形

    /// 生成一个词可能出现的形态，用于「目标词是否用上了」和拼写校验
    static func forms(of base: String) -> Set<String> {
        var s: Set<String> = [base]
        let vowels: Set<Character> = ["a", "e", "i", "o", "u"]

        let last = base.last ?? " "
        let lastTwo = base.suffix(2)

        // 复数 / 三单
        if base.hasSuffix("s") || base.hasSuffix("x") || base.hasSuffix("z")
            || lastTwo == "ch" || lastTwo == "sh" {
            s.insert(base + "es")
        } else if base.hasSuffix("y"), base.count > 1 {
            let prev = base[base.index(base.endIndex, offsetBy: -2)]
            if !vowels.contains(prev) {
                s.insert(String(base.dropLast()) + "ies")
            } else {
                s.insert(base + "s")
            }
        } else {
            s.insert(base + "s")
        }

        // 过去式
        if base.hasSuffix("e") {
            s.insert(base + "d")
        } else if base.hasSuffix("y"), base.count > 1 {
            let prev = base[base.index(base.endIndex, offsetBy: -2)]
            if !vowels.contains(prev) {
                s.insert(String(base.dropLast()) + "ied")
            } else {
                s.insert(base + "ed")
            }
        } else {
            s.insert(base + "ed")
            if !vowels.contains(last) && last != "w" && last != "x" && last != "y" {
                s.insert(base + String(last) + "ed")
            }
        }

        // 进行时
        s.insert(base + "ing")
        if base.hasSuffix("e") && !base.hasSuffix("ee") && base.count > 2 {
            s.insert(String(base.dropLast()) + "ing")
        } else if base.count >= 3 && !vowels.contains(last)
                    && last != "w" && last != "x" && last != "y" {
            s.insert(base + String(last) + "ing")
        }

        // 比较级 / 最高级
        s.insert(base + "er")
        s.insert(base + "est")
        if base.hasSuffix("y"), base.count > 1 {
            let stem = String(base.dropLast())
            s.insert(stem + "ier")
            s.insert(stem + "iest")
        }
        if base.hasSuffix("e") {
            s.insert(base + "r")
            s.insert(base + "st")
        }

        // 副词
        s.insert(base + "ly")
        if base.hasSuffix("y"), base.count > 1 {
            s.insert(String(base.dropLast()) + "ily")
        }
        if base.hasSuffix("le") {
            s.insert(String(base.dropLast()) + "y")
        }

        return s
    }

    /// 基础高频词，避免拼写检查误报
    static let commonWords: Set<String> = [
        "i", "me", "my", "mine", "you", "your", "yours", "he", "him", "his", "she", "her",
        "hers", "it", "its", "we", "us", "our", "ours", "they", "them", "their", "theirs",
        "am", "is", "are", "was", "were", "be", "been", "being", "do", "does", "did", "done",
        "have", "has", "had", "will", "would", "can", "could", "may", "might", "must",
        "shall", "should", "a", "an", "the", "and", "or", "but", "if", "so", "because",
        "although", "though", "while", "when", "where", "what", "which", "who", "whom",
        "whose", "why", "how", "that", "this", "these", "those", "there", "here", "not",
        "no", "yes", "very", "too", "also", "just", "only", "even", "still", "again",
        "then", "than", "now", "today", "tomorrow", "yesterday", "tonight", "always",
        "usually", "often", "sometimes", "never", "seldom", "already", "yet", "soon",
        "of", "to", "in", "on", "at", "by", "for", "from", "with", "without", "about",
        "into", "onto", "over", "under", "above", "below", "between", "among", "during",
        "before", "after", "since", "until", "through", "across", "against", "toward",
        "towards", "up", "down", "out", "off", "around", "back", "away", "near", "far",
        "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
        "first", "second", "third", "last", "next", "other", "another", "same", "different",
        "many", "much", "more", "most", "few", "little", "less", "least", "some", "any",
        "all", "both", "each", "every", "either", "neither", "none", "such", "own",
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "january", "february", "march", "april", "may", "june", "july", "august",
        "september", "october", "november", "december", "english", "chinese", "china",
        "iphone", "ipad", "app", "apps", "ok", "okay", "etc", "pm", "tv", "dvd",
        "mr", "mrs", "ms", "dr", "st", "kg", "km", "cm", "mm", "gb", "mb",
    ]
}

// MARK: - 批改结果

struct WritingIssue: Identifiable {
    enum Kind { case grammar, spelling, style }
    var id = UUID()
    var kind: Kind
    var name: String
    var sample: String
    var fix: String
}

enum OffTopic {
    case onTopic, slightlyOff, offTopic, tooShort

    var label: String {
        switch self {
        case .onTopic: return "切题"
        case .slightlyOff: return "有点偏"
        case .offTopic: return "跑题了"
        case .tooShort: return "写得太短"
        }
    }
}

struct WritingReport {
    var score: Int
    var wordCount: Int
    var sentenceCount: Int
    var usage: Int        // 0-30 必用词
    var length: Int       // 0-20 篇幅
    var grammar: Int      // 0-30 语法
    var structure: Int    // 0-20 结构
    var usedTargets: [String]
    var missedTargets: [String]
    var offTopic: OffTopic
    var offTopicNote: String
    var issues: [WritingIssue]
    var tips: [String]

    var gradeText: String {
        switch score {
        case 90...: return "很漂亮"
        case 75..<90: return "不错"
        case 60..<75: return "及格"
        default: return "再来一次"
        }
    }
}

// MARK: - 批改引擎

enum WritingGrader {

    static func check(_ raw: String, task: WritingTask, known: Set<String> = []) -> WritingReport {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = tokenize(text)
        let wordCount = words.count
        var issues: [WritingIssue] = []
        var tips: [String] = []

        // ---- 必用词覆盖 ----
        let lower = text.lowercased()
        var used: [String] = []
        var missed: [String] = []
        for (i, target) in task.targetWords.enumerated() {
            let id = i < task.targets.count ? task.targets[i] : target
            if containsWord(lower, target) {
                used.append(id)
            } else {
                missed.append(id)
            }
        }
        let cov = task.targetWords.isEmpty ? 1.0 : Double(used.count) / Double(task.targetWords.count)

        // ---- 篇幅 ----
        let ratio = task.minWords > 0 ? Double(wordCount) / Double(task.minWords) : 1
        var lengthScore = 0
        if ratio >= 1 { lengthScore = 20 }
        else if ratio >= 0.8 { lengthScore = 15 }
        else if ratio >= 0.6 { lengthScore = 11 }
        else if ratio >= 0.4 { lengthScore = 7 }
        else if wordCount > 0 { lengthScore = 3 }

        // ---- 句子 ----
        let sents = sentences(text)
        let sentenceCount = sents.count

        // ---- 语法规则 ----
        issues.append(contentsOf: grammarIssues(text))

        // ---- 拼写（有词表才查，历史回看时也能查） ----
        if !known.isEmpty {
            issues.append(contentsOf: WritingSpeller.check(text, known: known))
        }

        let grammarErrors = issues.filter { $0.kind == .grammar }.count
        let styleNotes = issues.filter { $0.kind == .style }.count
        let spellingErrors = issues.filter { $0.kind == .spelling }.count

        var grammarScore = 30 - grammarErrors * 6 - styleNotes * 2 - spellingErrors * 4
        if wordCount < 10 { grammarScore = min(grammarScore, 12) }
        grammarScore = max(0, grammarScore)

        // ---- 结构连贯 ----
        var st = 0
        if sentenceCount >= 4 { st += 8 }
        else if sentenceCount == 3 { st += 6 }
        else if sentenceCount == 2 { st += 3 }
        if hasConnector(text) { st += 6 }
        let avg = sentenceCount > 0 ? wordCount / sentenceCount : 0
        if avg >= 6 && avg <= 26 { st += 6 }
        else if avg > 0 { st += 3 }
        let structureScore = min(20, st)

        // ---- 跑题 ----
        let keyHit = task.topicKeys.filter { containsWord(lower, $0) }.count
        var off = OffTopic.onTopic
        var note = ""
        if wordCount < max(12, task.minWords / 3) {
            off = .tooShort
            note = "只写了 \(wordCount) 个词，太短了没法判断有没有跑题。先按要求写到 \(task.minWords) 词左右。"
        } else if cov >= 0.75 || (cov >= 0.5 && keyHit >= 2) {
            off = .onTopic
            note = "要求的 \(task.targetWords.count) 个词用上了 \(used.count) 个，内容贴在题目上。"
        } else if cov >= 0.34 || keyHit >= 2 {
            off = .slightlyOff
            note = "题目要求的词只用了 \(used.count)/\(task.targetWords.count) 个，读起来有点偏。把没用上的词补进去，内容会更贴题。"
        } else {
            off = .offTopic
            note = cov < 0.34
                ? "要求的词几乎没用上，写的内容和题目要求的场景也对不上。回到题目：\(task.title)"
                : "内容跑到了别的地方，题目问的是：\(task.title)"
        }

        // ---- 补充分项建议 ----
        if !missed.isEmpty {
            let names = zip(task.targetWords, task.targets)
                .filter { missed.contains($0.1) }
                .map { "「\($0.0)」" }
                .joined(separator: "、")
            tips.append("这些必用词还没写进去：\(names)")
        }
        if wordCount < task.minWords && wordCount > 0 {
            tips.append("还差 \(task.minWords - wordCount) 个词。可以补一句原因或者一个自己的例子。")
        }
        if sentenceCount <= 2 && wordCount >= 20 {
            tips.append("整段就 \(sentenceCount) 句，读起来太挤。按「一个意思一句」拆开。")
        }
        if !hasConnector(text) && wordCount >= 20 {
            tips.append("试试加个连接词：because / but / so / when / although，句子之间会更顺。")
        }
        if used.count == task.targetWords.count && wordCount >= task.minWords && grammarErrors == 0 {
            tips.append("必用词全用上了，长度也够，语法没查出明显问题。可以再读一遍，看看有没有更自然的说法。")
        }

        let usageScore = Int((cov * 30).rounded())
        var total = usageScore + lengthScore + grammarScore + structureScore

        // 跑题就别给高分了，分数和结论要一致
        switch off {
        case .offTopic: total = min(total, 55)
        case .slightlyOff: total = min(total, 78)
        case .tooShort: total = min(total, 70)
        case .onTopic: break
        }

        return WritingReport(
            score: min(100, max(0, total)),
            wordCount: wordCount,
            sentenceCount: sentenceCount,
            usage: usageScore,
            length: lengthScore,
            grammar: grammarScore,
            structure: structureScore,
            usedTargets: used,
            missedTargets: missed,
            offTopic: off,
            offTopicNote: note,
            issues: issues,
            tips: tips
        )
    }

    // MARK: 工具

    static func tokenize(_ text: String) -> [String] {
        text.split(whereSeparator: { !($0.isLetter || $0 == "'" || $0 == "-") })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    /// 正文里有没有这个单词（含常见词形），按词边界匹配
    static func containsWord(_ lowerText: String, _ word: String) -> Bool {
        let w = word.lowercased()
        if w.isEmpty { return false }
        if w.contains(" ") { return lowerText.contains(w) }
        let patterns = [w, w + "s", w + "es", w + "ed", w + "d", w + "ing", w + "er", w + "est"]
        for p in patterns {
            if hasToken(lowerText, p) { return true }
        }
        // 词尾去 e / 去 y / 双写辅音的变化
        if w.hasSuffix("e") {
            let stem = String(w.dropLast())
            if hasToken(lowerText, stem + "ing") || hasToken(lowerText, stem + "ed") { return true }
        }
        if w.hasSuffix("y") {
            let stem = String(w.dropLast())
            for p in ["ies", "ied", "ier", "iest"] where hasToken(lowerText, stem + p) {
                return true
            }
        }
        if w.count <= 6, let last = w.last, !"aeiou".contains(last) {
            let dbl = w + String(last)
            if hasToken(lowerText, dbl + "ed") || hasToken(lowerText, dbl + "ing") { return true }
        }
        return false
    }

    private static func hasToken(_ text: String, _ token: String) -> Bool {
        var start = text.startIndex
        while let r = text.range(of: token, range: start..<text.endIndex) {
            let before = r.lowerBound == text.startIndex
                ? nil : text[text.index(before: r.lowerBound)]
            let after = r.upperBound == text.endIndex
                ? nil : text[r.upperBound]
            let okBefore = before == nil || !(before!.isLetter)
            let okAfter = after == nil || !(after!.isLetter)
            if okBefore && okAfter { return true }
            start = r.upperBound
            if start >= text.endIndex { break }
        }
        return false
    }

    static func sentences(_ text: String) -> [String] {
        var out: [String] = []
        var cur = ""
        for ch in text {
            cur.append(ch)
            if ch == "." || ch == "!" || ch == "?" || ch == "\n" {
                let t = cur.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { out.append(t) }
                cur = ""
            }
        }
        let tail = cur.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { out.append(tail) }
        return out.filter { !$0.isEmpty }
    }

    static func hasConnector(_ text: String) -> Bool {
        let lower = text.lowercased()
        let list = ["because", "but", "so ", "when", "although", "though", "however",
                    "also", "then", "while", "if ", "and ", "or ", "after", "before",
                    "instead", "therefore", "besides", "finally", "first"]
        return list.contains { lower.contains($0) }
    }

    // MARK: 语法规则

    private static func grammarIssues(_ text: String) -> [WritingIssue] {
        var out: [WritingIssue] = []

        // 每种问题最多报 2 条，避免刷屏
        func add(_ kind: WritingIssue.Kind, _ name: String, _ sample: String, _ fix: String) {
            let n = out.filter { $0.name == name }.count
            if n >= 2 { return }
            out.append(WritingIssue(kind: kind, name: name, sample: sample, fix: fix))
        }

        // 1. 中文标点混入
        let cnPunct = ["，": ",", "。": ".", "！": "!", "？": "?", "；": ";",
                       "：": ":", "“": "\"", "”": "\"", "‘": "'", "’": "'", "（": "(", "）": ")"]
        for (cn, en) in cnPunct {
            if text.contains(cn) {
                add(.grammar, "用了中文标点", "文中出现了「\(cn)」",
                    "英文里用 \(en)，全角标点会让句子读起来像中文。")
            }
        }

        // 2. 句首没大写
        var lowerStarts: [String] = []
        for s in sentences(text) {
            guard let c = s.first else { continue }
            if c.isLowercase && c.isLetter {
                lowerStarts.append(String(s.prefix(24)))
            }
        }
        for s in lowerStarts.prefix(2) {
            add(.grammar, "句首字母没大写", s + "…", "每个句子的第一个字母要大写。")
        }

        // 3. 最后一句没有标点
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let last = trimmed.last, !".!?\"'".contains(last) {
            add(.grammar, "句末缺标点", String(trimmed.suffix(24)),
                "句子结尾补上 . ! 或 ?。")
        }

        // 4. 标点前多空格
        if let m = firstMatch(#"[ \t]+[,.;:!?]"#, text) {
            add(.style, "标点前多了一个空格", snippet(text, m),
                "英文标点要紧贴前面的词，比如 \"hello, world\" 而不是 \"hello , world\"。")
        }

        // 5. 重复词
        if let m = firstMatch(#"\b([A-Za-z]+)\s+\1\b"#, text) {
            add(.grammar, "同一个词连着写了两遍", snippet(text, m),
                "删掉重复的那个词。")
        }

        // 6. a / an
        for m in allMatches(#"\b(a|an)\s+([A-Za-z]+)"#, text).prefix(6) {
            let full = m.text
            let parts = full.split(separator: " ", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let art = parts[0].lowercased()
            let next = parts[1]
            guard let first = next.first, first.isLetter else { continue }
            let vowel = "aeiou".contains(Character(first.lowercased()))
            let silentH = ["hour", "honest", "honor", "honour"].contains { next.lowercased().hasPrefix($0) }
            let youSound = ["university", "user", "useful", "unit", "european", "one", "once"]
                .contains { next.lowercased().hasPrefix($0) }
            let needAn = (vowel && !youSound) || silentH
            if art == "a" && needAn {
                add(.grammar, "a / an 用错了", full,
                    "「\(next)」前面应该用 an：an \(next)。")
            } else if art == "an" && !needAn {
                add(.grammar, "a / an 用错了", full,
                    "「\(next)」前面应该用 a：a \(next)。")
            }
        }

        // 7. 小写 i
        if let m = firstMatch(#"(^|\s)i(\s|'|,|\.)"#, text) {
            add(.grammar, "小写的 i", snippet(text, m),
                "英语里的「我」永远大写：I。")
        }

        // 8. 主谓一致（高频硬规则）
        let subjectRules: [(String, String, String)] = [
            (#"\b(I)\s+is\b"#, "I 后面用了 is", "I 后面用 am，过去时用 was。"),
            (#"\b(we|they|you)\s+is\b"#, "we/they/you 后面用了 is", "复数主语用 are：we are / they are / you are。"),
            (#"\b(he|she|it)\s+are\b"#, "he/she/it 后面用了 are", "单数主语用 is：he is / she is / it is。"),
            (#"\b(he|she|it)\s+(don't|do not)\b"#, "he/she/it 后面用了 don't", "第三人称单数用 doesn't。"),
            (#"\b(he|she|it)\s+have\b"#, "he/she/it 后面用了 have", "第三人称单数用 has。"),
            (#"\bpeople\s+is\b"#, "people 后面用了 is", "people 是复数：people are。"),
        ]
        for (pat, name, fix) in subjectRules {
            if let m = firstMatch(pat, text, caseInsensitive: true) {
                add(.grammar, name, snippet(text, m), fix)
            }
        }

        // 9. 不可数名词加了复数
        let uncountable = ["informations", "advices", "equipments", "furnitures",
                           "homeworks", "knowledges", "luggages", "musics", "softwares",
                           "staffs", "newses", "moneys", "traffics"]
        for u in uncountable {
            if let m = firstMatch("\\b" + u + "\\b", text, caseInsensitive: true) {
                add(.grammar, "不可数名词加了 s", snippet(text, m),
                    "「\(u)」是不可数名词，不加 s，也不加 a。")
            }
        }

        // 10. 中式英语 / 常见搭配错
        let chenglish: [(String, String, String)] = [
            (#"\bvery\s+(like|love|enjoy|hate)\b"#, "very + 动词", "very 不能直接修饰动词，用 really like 或者 like ... very much。"),
            (#"\bopen\s+the\s+(light|lights|TV|computer)\b"#, "open the light", "开灯/开电视用 turn on，关用 turn off。"),
            (#"\bclose\s+the\s+(light|lights|TV|computer)\b"#, "close the light", "关灯/关电视用 turn off。"),
            (#"\blearn\s+(a\s+lot\s+of\s+)?knowledge\b"#, "learn knowledge", "knowledge 搭配 gain / get，不用 learn。"),
            (#"\bpersons\b"#, "persons", "日常说 people 更自然。"),
            (#"\b(I|we|they|you|he|she|it)\s+\w*\s*everyday\b"#, "everyday 当副词", "everyday 是形容词，表示「每天的」要分开写 every day。"),
            (#"\bdiscuss\s+about\b"#, "discuss about", "discuss 后面直接跟宾语，不要 about。"),
            (#"\baccording\s+to\s+me\b"#, "according to me", "说自己用 in my opinion。"),
            (#"\bmore\s+better\b"#, "more better", "better 已经是比较级，前面不用 more。"),
            (#"\bcan\s+be\s+able\s+to\b"#, "can be able to", "can 和 be able to 选一个就行。"),
        ]
        for (pat, name, fix) in chenglish {
            if let m = firstMatch(pat, text, caseInsensitive: true) {
                add(.grammar, name, snippet(text, m), fix)
            }
        }

        // 11. 超长句（提示，不算错）
        for s in sentences(text) {
            let n = tokenize(s).count
            if n > 45 {
                add(.style, "句子太长了", String(s.prefix(30)) + "…",
                    "这句 \(n) 个词，一口气读不完。在 and / but / because 处断开成两句。")
                break
            }
        }

        // 12. 双空格
        if let m = firstMatch("[^ ]  {2,}[^ ]", text) {
            add(.style, "中间多了连续空格", snippet(text, m),
                "词与词之间留一个空格就够。")
        }

        return out
    }

    // MARK: 正则辅助

    struct Match {
        let text: String
        let range: Range<String.Index>
    }

    static func firstMatch(_ pattern: String, _ text: String, caseInsensitive: Bool = false) -> Match? {
        allMatches(pattern, text, caseInsensitive: caseInsensitive).first
    }

    static func allMatches(_ pattern: String, _ text: String, caseInsensitive: Bool = false) -> [Match] {
        var opts: NSRegularExpression.Options = []
        if caseInsensitive { opts.insert(.caseInsensitive) }
        guard let re = try? NSRegularExpression(pattern: pattern, options: opts) else { return [] }
        let ns = text as NSString
        let raw = re.matches(in: text, range: NSRange(location: 0, length: ns.length))
        return raw.compactMap { m in
            guard let r = Range(m.range, in: text) else { return nil }
            return Match(text: String(text[r]), range: r)
        }
    }

    /// 取问题前后一小段，方便用户定位
    static func snippet(_ text: String, _ m: Match) -> String {
        let pad = 16
        let start = text.index(m.range.lowerBound, offsetBy: -pad, limitedBy: text.startIndex) ?? text.startIndex
        let end = text.index(m.range.upperBound, offsetBy: pad, limitedBy: text.endIndex) ?? text.endIndex
        var s = String(text[start..<end]).replacingOccurrences(of: "\n", with: " ")
        if start != text.startIndex { s = "…" + s }
        if end != text.endIndex { s += "…" }
        return s
    }
}

// MARK: - 拼写检查（提交时单独跑，避免正文里每个词都算一次）

enum WritingSpeller {
    /// 返回最多 3 条高置信拼写建议
    static func check(_ text: String, known: Set<String>) -> [WritingIssue] {
        // 按长度分桶，只跟长度相差 1 以内的词比
        var buckets: [Int: [String]] = [:]
        for k in known {
            buckets[k.count, default: []].append(k)
        }

        var out: [WritingIssue] = []
        var seen = Set<String>()
        var checked = 0

        for raw in WritingGrader.tokenize(text) {
            let w = raw.lowercased().replacingOccurrences(of: "'s", with: "")
            guard w.count >= 3, w.count <= 20 else { continue }
            guard w.allSatisfy({ $0.isLetter }) else { continue }
            if known.contains(w) || seen.contains(w) { continue }
            seen.insert(w)
            checked += 1
            if checked > 12 { break }

            if let sug = nearest(w, buckets: buckets) {
                out.append(WritingIssue(
                    kind: .spelling,
                    name: "疑似拼写错误：\(w)",
                    sample: "\(w) → \(sug)",
                    fix: "你是不是想写「\(sug)」？如果是人名、地名或专有名词，这条可以忽略。"
                ))
                if out.count >= 3 { break }
            }
        }
        return out
    }

    private static func nearest(_ word: String, buckets: [Int: [String]]) -> String? {
        let n = word.count
        for len in [n - 1, n, n + 1] {
            guard let list = buckets[len] else { continue }
            for cand in list where withinOne(word, cand) {
                return cand
            }
        }
        return nil
    }

    private static func withinOne(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        if abs(x.count - y.count) > 1 { return false }
        if x.count == y.count {
            var diff = 0
            for i in 0..<x.count {
                if x[i] != y[i] {
                    diff += 1
                    if diff > 1 { return false }
                }
            }
            return diff == 1
        }
        let short = x.count < y.count ? x : y
        let long = x.count < y.count ? y : x
        var i = 0, j = 0
        var skipped = false
        while i < short.count && j < long.count {
            if short[i] == long[j] {
                i += 1
                j += 1
            } else {
                if skipped { return false }
                skipped = true
                j += 1
            }
        }
        return true
    }
}
