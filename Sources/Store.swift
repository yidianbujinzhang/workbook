import Foundation
import SwiftUI

// MARK: - 词库

final class Library: ObservableObject {
    @Published var words: [Word] = []
    @Published var loading = true
    @Published var errorMessage: String?

    private var index: [String: Word] = [:]
    private var loaded = false
    private var byLevel: [String: [Word]] = [:]

    func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        DispatchQueue.global(qos: .userInitiated).async {
            guard let url = Bundle.main.url(forResource: "words", withExtension: "json") else {
                DispatchQueue.main.async {
                    self.errorMessage = "词库文件缺失"
                    self.loading = false
                }
                return
            }
            do {
                let data = try Data(contentsOf: url)
                let list = try JSONDecoder().decode([Word].self, from: data)
                var idx = [String: Word](minimumCapacity: list.count)
                var lv = [String: [Word]]()
                for w in list {
                    idx[w.id] = w
                    lv[w.lv, default: []].append(w)
                }
                for k in lv.keys {
                    lv[k]?.sort { $0.w.localizedStandardCompare($1.w) == .orderedAscending }
                }
                DispatchQueue.main.async {
                    self.words = list
                    self.index = idx
                    self.byLevel = lv
                    self.topicCache = nil
                    self.formCache = nil
                    self.loading = false
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = "词库解析失败：\(error.localizedDescription)"
                    self.loading = false
                }
            }
        }
    }

    func word(_ id: String) -> Word? { index[id] }

    func levelWords(_ level: Level) -> [Word] { byLevel[level.rawValue] ?? [] }

    func search(_ q: String, level: Level? = nil) -> [Word] {
        let key = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var pool = words
        if let lv = level {
            pool = pool.filter { $0.lv == lv.rawValue }
        }
        guard !key.isEmpty else { return pool }
        var exact: [Word] = []
        var prefix: [Word] = []
        var contain: [Word] = []
        for w in pool {
            let lw = w.w.lowercased()
            if lw == key {
                exact.append(w)
            } else if lw.hasPrefix(key) {
                prefix.append(w)
            } else if lw.contains(key) {
                contain.append(w)
            } else if w.zh.contains(where: { $0.z.contains(key) }) {
                contain.append(w)
            }
        }
        return exact + prefix + contain
    }

    func counts() -> [String: Int] {
        byLevel.mapValues { $0.count }
    }

    func topicWords(_ tp: String) -> [Word] {
        guard !tp.isEmpty else { return [] }
        return words.filter { $0.tp == tp }
    }

    private var topicCache: [(String, Int)]?

    /// 词库里每个词的常见词形，拼写检查用；第一次用到时构建一次
    private var formCache: Set<String>?

    func knownForms() -> Set<String> {
        if let c = formCache { return c }
        var set = Set<String>(minimumCapacity: words.count * 8)
        for w in words {
            let base = w.w.lowercased()
            guard !base.isEmpty else { continue }
            set.formUnion(WritingDesk.forms(of: base))
        }
        set.formUnion(WritingDesk.commonWords)
        formCache = set
        return set
    }

    /// 话题列表（话题, 词数），按词数从多到少，只算一次
    func topicList() -> [(String, Int)] {
        if let c = topicCache { return c }
        var m: [String: Int] = [:]
        for w in words where !w.tp.isEmpty {
            m[w.tp, default: 0] += 1
        }
        let sorted = m.sorted { a, b in
            if a.value != b.value { return a.value > b.value }
            return a.key < b.key
        }
        var list: [(String, Int)] = []
        list.reserveCapacity(sorted.count)
        for kv in sorted {
            list.append((kv.key, kv.value))
        }
        topicCache = list
        return list
    }
}

// MARK: - 设置

struct AppSettings: Codable {
    var dailyNew: Int = 15
    var accent: String = "us"          // us / uk
    var startLevel: String = "A2"
    var reviewLimit: Int = 120
    var autoSpeak: Bool = true
    var showEN: Bool = true
    var remindOn: Bool = false
    var remindHour: Int = 20
    var remindMinute: Int = 0
    /// e2c 英→中（默认，先看英文回想中文）/ c2e 中→英（看中文回想英文）
    var cardDirection: String = "e2c"
    /// 自由学习每个等级上次看到第几个词
    var freePos: [String: Int] = [:]

    init() {}

    private enum K: String, CodingKey {
        case dailyNew, accent, startLevel, reviewLimit, autoSpeak, showEN
        case remindOn, remindHour, remindMinute, cardDirection, freePos
    }

    /// 手写解码：老版本 settings.json 没有新字段也能读，不会把已有设置清掉
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        dailyNew = (try? c.decode(Int.self, forKey: .dailyNew)) ?? 15
        accent = (try? c.decode(String.self, forKey: .accent)) ?? "us"
        startLevel = (try? c.decode(String.self, forKey: .startLevel)) ?? "A2"
        reviewLimit = (try? c.decode(Int.self, forKey: .reviewLimit)) ?? 120
        autoSpeak = (try? c.decode(Bool.self, forKey: .autoSpeak)) ?? true
        showEN = (try? c.decode(Bool.self, forKey: .showEN)) ?? true
        remindOn = (try? c.decode(Bool.self, forKey: .remindOn)) ?? false
        remindHour = (try? c.decode(Int.self, forKey: .remindHour)) ?? 20
        remindMinute = (try? c.decode(Int.self, forKey: .remindMinute)) ?? 0
        cardDirection = (try? c.decode(String.self, forKey: .cardDirection)) ?? "e2c"
        freePos = (try? c.decode([String: Int].self, forKey: .freePos)) ?? [:]
    }
}

// MARK: - 答题统计

struct AnswerStats: Codable {
    var total: Int = 0
    var correct: Int = 0
    /// 按评价档位累计：key 是 "0"/"3"/"4"/"5"
    var byGrade: [String: Int] = [:]

    init() {}

    private enum K: String, CodingKey { case total, correct, byGrade }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        total = (try? c.decode(Int.self, forKey: .total)) ?? 0
        correct = (try? c.decode(Int.self, forKey: .correct)) ?? 0
        byGrade = (try? c.decode([String: Int].self, forKey: .byGrade)) ?? [:]
    }

    var accuracy: Double {
        total == 0 ? 0 : Double(correct) / Double(total)
    }

    /// 忘记次数（grade 0）
    var forgets: Int { byGrade["0"] ?? 0 }
}

// MARK: - 备份

struct Backup: Codable {
    var cards: [String: CardState]
    var history: [String: Int]
    var settings: AppSettings
    var favs: [String]
    var picks: [String]
    var wrongs: [String: Int]
    var stats: AnswerStats
    var writings: [String: WritingEntry]
    var exportedAt: Date

    init(cards: [String: CardState], history: [String: Int], settings: AppSettings,
         favs: [String], picks: [String], wrongs: [String: Int],
         stats: AnswerStats, writings: [String: WritingEntry] = [:], exportedAt: Date) {
        self.cards = cards
        self.history = history
        self.settings = settings
        self.favs = favs
        self.picks = picks
        self.wrongs = wrongs
        self.stats = stats
        self.writings = writings
        self.exportedAt = exportedAt
    }

    private enum K: String, CodingKey {
        case cards, history, settings, favs, picks, wrongs, stats, writings, exportedAt
    }

    /// 兼容老备份文件：缺字段时给默认值，不会整份导入失败
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        cards = (try? c.decode([String: CardState].self, forKey: .cards)) ?? [:]
        history = (try? c.decode([String: Int].self, forKey: .history)) ?? [:]
        settings = (try? c.decode(AppSettings.self, forKey: .settings)) ?? AppSettings()
        favs = (try? c.decode([String].self, forKey: .favs)) ?? []
        picks = (try? c.decode([String].self, forKey: .picks)) ?? []
        wrongs = (try? c.decode([String: Int].self, forKey: .wrongs)) ?? [:]
        stats = (try? c.decode(AnswerStats.self, forKey: .stats)) ?? AnswerStats()
        writings = (try? c.decode([String: WritingEntry].self, forKey: .writings)) ?? [:]
        exportedAt = (try? c.decode(Date.self, forKey: .exportedAt)) ?? Date()
    }
}

// MARK: - 生词本、错词本与今日计划

struct PlanData: Codable {
    var favs: [String] = []
    var picks: [String] = []
    /// 错词本：词 id -> 答错次数
    var wrongs: [String: Int] = [:]

    init(favs: [String] = [], picks: [String] = [], wrongs: [String: Int] = [:]) {
        self.favs = favs
        self.picks = picks
        self.wrongs = wrongs
    }

    private enum K: String, CodingKey { case favs, picks, wrongs }

    /// 兼容老 plan.json：没有 wrongs 字段时给空表，收藏和计划不会丢
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        favs = (try? c.decode([String].self, forKey: .favs)) ?? []
        picks = (try? c.decode([String].self, forKey: .picks)) ?? []
        wrongs = (try? c.decode([String: Int].self, forKey: .wrongs)) ?? [:]
    }
}

// MARK: - 学习记录

final class Store: ObservableObject {
    @Published private(set) var cards: [String: CardState] = [:]
    @Published var settings = AppSettings()
    @Published private(set) var history: [String: Int] = [:]
    @Published private(set) var favs: Set<String> = []
    @Published private(set) var picks: [String] = []
    /// 错词本：答错自动收录，答对两次自动移出
    @Published private(set) var wrongs: [String: Int] = [:]
    @Published private(set) var stats = AnswerStats()
    /// 每日写作记录：dayKey -> 当天那一篇
    @Published private(set) var writings: [String: WritingEntry] = [:]
    /// 当前「日期戳」，用来感知跨天。过了晚 12 点把它换掉，界面上的待复习数才会跟着变
    @Published private(set) var dayStamp = Store.dayKey()

    private let dir: URL
    private var cardsURL: URL { dir.appendingPathComponent("cards.json") }
    private var settingsURL: URL { dir.appendingPathComponent("settings.json") }
    private var historyURL: URL { dir.appendingPathComponent("history.json") }
    private var planURL: URL { dir.appendingPathComponent("plan.json") }
    private var statsURL: URL { dir.appendingPathComponent("stats.json") }
    private var writingURL: URL { dir.appendingPathComponent("writing.json") }

    init() {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        dir = d
        load()
    }

    // MARK: 持久化

    private func load() {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .secondsSince1970
        if let d = try? Data(contentsOf: cardsURL),
           let c = try? dec.decode([String: CardState].self, from: d) {
            cards = c
        }
        if let d = try? Data(contentsOf: settingsURL),
           let s = try? JSONDecoder().decode(AppSettings.self, from: d) {
            settings = s
        }
        if let d = try? Data(contentsOf: historyURL),
           let h = try? JSONDecoder().decode([String: Int].self, from: d) {
            history = h
        }
        if let d = try? Data(contentsOf: planURL),
           let p = try? JSONDecoder().decode(PlanData.self, from: d) {
            favs = Set(p.favs)
            picks = p.picks
            wrongs = p.wrongs
        }
        if let d = try? Data(contentsOf: statsURL),
           let s = try? JSONDecoder().decode(AnswerStats.self, from: d) {
            stats = s
        }
        if let d = try? Data(contentsOf: writingURL),
           let w = try? dec.decode([String: WritingEntry].self, from: d) {
            writings = w
        }
    }

    private func saveCards() {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .secondsSince1970
        if let d = try? enc.encode(cards) {
            try? d.write(to: cardsURL, options: .atomic)
        }
    }

    func saveSettings() {
        if let d = try? JSONEncoder().encode(settings) {
            try? d.write(to: settingsURL, options: .atomic)
        }
    }

    private func saveHistory() {
        if let d = try? JSONEncoder().encode(history) {
            try? d.write(to: historyURL, options: .atomic)
        }
    }

    private func savePlan() {
        let p = PlanData(favs: Array(favs), picks: picks, wrongs: wrongs)
        if let d = try? JSONEncoder().encode(p) {
            try? d.write(to: planURL, options: .atomic)
        }
    }

    private func saveStats() {
        if let d = try? JSONEncoder().encode(stats) {
            try? d.write(to: statsURL, options: .atomic)
        }
    }

    private func saveWritings() {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .secondsSince1970
        if let d = try? enc.encode(writings) {
            try? d.write(to: writingURL, options: .atomic)
        }
    }

    // MARK: 每日写作

    func writingEntry(_ day: String) -> WritingEntry? { writings[day] }

    var todayWriting: WritingEntry? { writings[Store.dayKey()] }

    /// 同一天多次提交只留一条，分数记最高的一次
    func saveWriting(_ entry: WritingEntry) {
        var e = entry
        if let old = writings[entry.day] {
            e.best = max(old.best, entry.best)
            e.attempts = old.attempts + 1
        } else {
            e.attempts = 1
        }
        writings[e.day] = e
        saveWritings()
    }

    var writingCount: Int { writings.count }

    /// 连续写作天数（今天还没写就从昨天往回数）
    var writingStreak: Int {
        let cal = Calendar.current
        var day = Date()
        if writings[Store.dayKey(day)] == nil {
            guard let y = cal.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = y
        }
        var n = 0
        while writings[Store.dayKey(day)] != nil && n < 4000 {
            n += 1
            guard let p = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = p
        }
        return n
    }

    /// 往期作文，新的在前
    func recentWritings(limit: Int = 30) -> [WritingEntry] {
        writings.values
            .sorted { $0.day > $1.day }
            .prefix(limit)
            .map { $0 }
    }

    // MARK: 备份 / 恢复

    func exportBackup() -> URL? {
        let b = Backup(cards: cards, history: history, settings: settings,
                       favs: Array(favs), picks: picks, wrongs: wrongs,
                       stats: stats, writings: writings, exportedAt: Date())
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .secondsSince1970
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let d = try? enc.encode(b) else { return nil }
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmm"
        let name = "单词本备份-\(f.string(from: Date())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try d.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    func importBackup(from url: URL) -> Bool {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url) else { return false }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .secondsSince1970
        guard let b = try? dec.decode(Backup.self, from: d) else { return false }
        cards = b.cards
        history = b.history
        settings = b.settings
        favs = Set(b.favs)
        picks = b.picks
        wrongs = b.wrongs
        stats = b.stats
        writings = b.writings
        saveCards()
        saveHistory()
        saveSettings()
        savePlan()
        saveStats()
        saveWritings()
        return true
    }

    // MARK: 生词本 / 今日计划

    func isFav(_ id: String) -> Bool { favs.contains(id) }

    var favCount: Int { favs.count }

    func toggleFav(_ id: String) {
        if favs.contains(id) { favs.remove(id) } else { favs.insert(id) }
        savePlan()
    }

    func isPicked(_ id: String) -> Bool { picks.contains(id) }

    var pickCount: Int { picks.count }

    func togglePick(_ id: String) {
        if let i = picks.firstIndex(of: id) {
            picks.remove(at: i)
        } else {
            picks.append(id)
        }
        savePlan()
    }

    /// 批量加入今日计划（按话题学习、错词专项都用它）
    @discardableResult
    func addPicks(_ ids: [String]) -> Int {
        var added = 0
        for id in ids where !picks.contains(id) {
            picks.append(id)
            added += 1
        }
        if added > 0 { savePlan() }
        return added
    }

    // MARK: 错词本

    func isWrong(_ id: String) -> Bool { wrongs[id] != nil }

    var wrongCount: Int { wrongs.count }

    /// 错词本里的词，答错次数多的排前面
    func wrongIDs() -> [String] {
        wrongs.sorted { a, b in
            if a.value != b.value { return a.value > b.value }
            return a.key < b.key
        }.map { $0.key }
    }

    func clearWrong(_ id: String) {
        wrongs.removeValue(forKey: id)
        savePlan()
    }

    func clearAllWrongs() {
        wrongs = [:]
        savePlan()
    }

    /// 组装今日队列：手动计划 → 生词本 → 到期复习 → 自动新词
    func buildQueue(from lib: Library, reviewLimit: Int) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        func push(_ ids: [String]) {
            for id in ids where !seen.contains(id) && lib.word(id) != nil {
                seen.insert(id)
                out.append(id)
            }
        }

        // 1. 手动挑的词，最高优先
        push(picks)

        // 2. 生词本里到期或没学过的
        let favDue = favs.filter { id in
            guard let c = cards[id] else { return true }
            return c.seen == 0 || c.due < Store.dueCutoff
        }.sorted { a, b in
            (cards[a]?.due ?? Date.distantPast) < (cards[b]?.due ?? Date.distantPast)
        }
        push(favDue)

        // 2.5 错词本里到期或没学过的，优先于普通到期
        let wrongDue = wrongIDs().filter { id in
            guard let c = cards[id] else { return true }
            return c.seen == 0 || c.due < Store.dueCutoff
        }
        push(wrongDue)

        // 3. 普通到期复习
        push(dueIDs())

        // 4. 自动排的新词
        let quota = max(0, settings.dailyNew - todayNewLearned)
        if quota > 0 { push(newIDs(from: lib, limit: quota)) }

        return Array(out.prefix(max(reviewLimit, 20)))
    }

    // MARK: 查询

    /// 复习到期判定基准：以自然日为界（晚 12 点切天）
    /// 只要 due 落在今天 24:00 之前，今天的任意时刻打开软件都算到期
    static var dueCutoff: Date {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        return cal.date(byAdding: .day, value: 1, to: start) ?? Date()
    }

    /// App 回到前台 / 长时间挂着时调用：跨过晚 12 点就把界面刷新一遍
    @discardableResult
    func refreshDayIfNeeded() -> Bool {
        let k = Store.dayKey()
        guard k != dayStamp else { return false }
        dayStamp = k
        return true
    }

    /// 这张卡今天（或更早）是否该复习
    func isDue(_ c: CardState) -> Bool {
        c.seen > 0 && c.due < Store.dueCutoff
    }

    func state(_ id: String) -> CardState { cards[id] ?? CardState() }

    var learnedCount: Int { cards.values.filter { $0.seen > 0 }.count }

    /// 今天首次学习的新词数量（用来控制每日新词配额）
    var todayNewLearned: Int {
        let key = Store.dayKey()
        return cards.values.filter { $0.seen == 1 && Store.dayKey($0.firstAt) == key }.count
    }

    var masteredCount: Int { cards.values.filter { $0.reps >= 3 && $0.interval >= 21 }.count }

    var dueCount: Int {
        let cutoff = Store.dueCutoff
        return cards.values.filter { $0.seen > 0 && $0.due < cutoff }.count
    }

    func dueIDs() -> [String] {
        let cutoff = Store.dueCutoff
        return cards.filter { $0.value.seen > 0 && $0.value.due < cutoff }
            .sorted { a, b in
                if a.value.due != b.value.due { return a.value.due < b.value.due }
                return a.value.lastAt < b.value.lastAt   // 同一天到期时，越久没看的排前面
            }
            .map { $0.key }
    }

    func learnedIDs() -> [String] {
        cards.filter { $0.value.seen > 0 }
            .sorted { $0.value.lastAt > $1.value.lastAt }
            .map { $0.key }
    }

    /// 已学过的词条，写作出题用
    func learnedWords(from lib: Library) -> [Word] {
        learnedIDs().compactMap { lib.word($0) }
    }

    /// 未学过的词，按等级从低到高、同级按字母序
    func newIDs(from lib: Library, limit: Int) -> [String] {
        let start = Level(rawValue: settings.startLevel) ?? .a2
        var pool: [Word] = []
        for lv in Level.allCases where lv.rank >= start.rank {
            let ws = lib.levelWords(lv).filter { cards[$0.id] == nil }
            pool.append(contentsOf: ws)
            if pool.count >= limit { break }
        }
        return pool.prefix(limit).map { $0.id }
    }

    // MARK: 记录

    func record(_ id: String, grade: Int) {
        var s = state(id)
        s = SM2.next(s, grade: grade)
        cards[id] = s
        saveCards()

        var planChanged = false
        // 学过的词从今日计划里摘掉
        if let i = picks.firstIndex(of: id) {
            picks.remove(at: i)
            planChanged = true
        }
        // 错词本：答错累加，答对一次抵一次，抵完自动移出
        if grade < 3 {
            wrongs[id, default: 0] += 1
            planChanged = true
        } else if let n = wrongs[id] {
            if n <= 1 {
                wrongs.removeValue(forKey: id)
            } else {
                wrongs[id] = n - 1
            }
            planChanged = true
        }
        if planChanged { savePlan() }

        stats.total += 1
        if grade >= 3 { stats.correct += 1 }
        stats.byGrade[String(grade), default: 0] += 1
        saveStats()

        bumpToday()
    }

    private func bumpToday() {
        let key = Store.dayKey()
        history[key, default: 0] += 1
        saveHistory()
    }

    static func dayKey(_ d: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    var todayCount: Int { history[Store.dayKey()] ?? 0 }

    /// 连续学习天数（今天还没学则从昨天往回数）
    var streak: Int {
        let cal = Calendar.current
        var day = Date()
        if history[Store.dayKey(day)] == nil {
            guard let y = cal.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = y
        }
        var n = 0
        while history[Store.dayKey(day)] != nil {
            n += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
            if n > 3650 { break }
        }
        return n
    }

    /// 最近 N 天的每日数量，用于小热力图
    func recent(_ days: Int) -> [(String, Int)] {
        let cal = Calendar.current
        var out: [(String, Int)] = []
        for i in stride(from: days - 1, through: 0, by: -1) {
            guard let d = cal.date(byAdding: .day, value: -i, to: Date()) else { continue }
            let k = Store.dayKey(d)
            out.append((k, history[k] ?? 0))
        }
        return out
    }

    // MARK: 统计

    /// 未来 N 天每天到期的数量，第 0 格是“今天（含已逾期）”
    func dueForecast(_ days: Int) -> [(String, Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let n = max(days, 1)
        var buckets = [Int](repeating: 0, count: n)
        for c in cards.values where c.seen > 0 {
            let target = cal.startOfDay(for: c.due)
            let d = cal.dateComponents([.day], from: today, to: target).day ?? 0
            if d <= 0 {
                buckets[0] += 1
            } else if d < n {
                buckets[d] += 1
            }
        }
        var out: [(String, Int)] = []
        out.reserveCapacity(n)
        for i in 0..<n {
            let label: String
            if i == 0 {
                label = "今天"
            } else if i == 1 {
                label = "明天"
            } else {
                label = "+\(i)天"
            }
            out.append((label, buckets[i]))
        }
        return out
    }

    /// 每个等级的（等级, 已学, 总数）
    func levelProgress(_ lib: Library) -> [(Level, Int, Int)] {
        var out: [(Level, Int, Int)] = []
        for lv in Level.allCases {
            let ws = lib.levelWords(lv)
            var learned = 0
            for w in ws where cards[w.id] != nil {
                learned += 1
            }
            out.append((lv, learned, ws.count))
        }
        return out
    }

    /// 最近 30 天里有学习记录的日子里，平均每天学多少
    var avgPerDay: Double {
        let h = recent(30)
        var active = 0
        var total = 0
        for item in h {
            if item.1 > 0 {
                active += 1
                total += item.1
            }
        }
        guard active > 0 else { return 0 }
        return Double(total) / Double(active)
    }

    func resetAll() {
        cards = [:]
        history = [:]
        wrongs = [:]
        stats = AnswerStats()
        writings = [:]
        saveCards()
        saveHistory()
        savePlan()
        saveStats()
        saveWritings()
    }
}
