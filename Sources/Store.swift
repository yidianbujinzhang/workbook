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
}

// MARK: - 学习记录

final class Store: ObservableObject {
    @Published private(set) var cards: [String: CardState] = [:]
    @Published var settings = AppSettings()
    @Published private(set) var history: [String: Int] = [:]

    private let dir: URL
    private var cardsURL: URL { dir.appendingPathComponent("cards.json") }
    private var settingsURL: URL { dir.appendingPathComponent("settings.json") }
    private var historyURL: URL { dir.appendingPathComponent("history.json") }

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
