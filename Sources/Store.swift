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

    init() {}

    private enum K: String, CodingKey {
        case dailyNew, accent, startLevel, reviewLimit, autoSpeak, showEN
        case remindOn, remindHour, remindMinute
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
    }
}

// MARK: - 备份

struct Backup: Codable {
    var cards: [String: CardState]
    var history: [String: Int]
    var settings: AppSettings
    var favs: [String]
    var picks: [String]
    var exportedAt: Date
}

// MARK: - 生词本与今日计划

struct PlanData: Codable {
    var favs: [String] = []
    var picks: [String] = []
}

// MARK: - 学习记录

final class Store: ObservableObject {
    @Published private(set) var cards: [String: CardState] = [:]
    @Published var settings = AppSettings()
    @Published private(set) var history: [String: Int] = [:]
    @Published private(set) var favs: Set<String> = []
    @Published private(set) var picks: [String] = []

    private let dir: URL
    private var cardsURL: URL { dir.appendingPathComponent("cards.json") }
    private var settingsURL: URL { dir.appendingPathComponent("settings.json") }
    private var historyURL: URL { dir.appendingPathComponent("history.json") }
    private var planURL: URL { dir.appendingPathComponent("plan.json") }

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
        let p = PlanData(favs: Array(favs), picks: picks)
        if let d = try? JSONEncoder().encode(p) {
            try? d.write(to: planURL, options: .atomic)
        }
    }

    // MARK: 备份 / 恢复

    func exportBackup() -> URL? {
        let b = Backup(cards: cards, history: history, settings: settings,
                       favs: Array(favs), picks: picks, exportedAt: Date())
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
        saveCards()
        saveHistory()
        saveSettings()
        savePlan()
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

    /// 组装今日队列：手动计划 → 生词本 → 到期复习 → 自动新词
    func buildQueue(from lib: Library, reviewLimit: Int) -> [String] {
        let now = Date()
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
            return c.seen == 0 || c.due <= now
        }.sorted { a, b in
            (cards[a]?.due ?? Date.distantPast) < (cards[b]?.due ?? Date.distantPast)
        }
        push(favDue)

        // 3. 普通到期复习
        push(dueIDs())

        // 4. 自动排的新词
        let quota = max(0, settings.dailyNew - todayNewLearned)
        if quota > 0 { push(newIDs(from: lib, limit: quota)) }

        return Array(out.prefix(max(reviewLimit, 20)))
    }

    // MARK: 查询

    func state(_ id: String) -> CardState { cards[id] ?? CardState() }

    var learnedCount: Int { cards.values.filter { $0.seen > 0 }.count }

    /// 今天首次学习的新词数量（用来控制每日新词配额）
    var todayNewLearned: Int {
        let key = Store.dayKey()
        return cards.values.filter { $0.seen == 1 && Store.dayKey($0.firstAt) == key }.count
    }

    var masteredCount: Int { cards.values.filter { $0.reps >= 3 && $0.interval >= 21 }.count }

    var dueCount: Int {
        let now = Date()
        return cards.values.filter { $0.seen > 0 && $0.due <= now }.count
    }

    func dueIDs() -> [String] {
        let now = Date()
        return cards.filter { $0.value.seen > 0 && $0.value.due <= now }
            .sorted { $0.value.due < $1.value.due }
            .map { $0.key }
    }

    func learnedIDs() -> [String] {
        cards.filter { $0.value.seen > 0 }
            .sorted { $0.value.lastAt > $1.value.lastAt }
            .map { $0.key }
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
        // 学过的词从今日计划里摘掉
        if let i = picks.firstIndex(of: id) {
            picks.remove(at: i)
            savePlan()
        }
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

    func resetAll() {
        cards = [:]
        history = [:]
        saveCards()
        saveHistory()
    }
}
