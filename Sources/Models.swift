import Foundation

// MARK: - 词条

struct Sense: Codable, Hashable, Identifiable {
    var id: String { p + z }
    let p: String   // 词性
    let z: String   // 中文释义
    let e: String   // 英文释义
}

struct ExSentence: Codable, Hashable, Identifiable {
    var id: String { e }
    let e: String   // 英文例句
    let z: String   // 中文翻译
}

struct Word: Codable, Identifiable, Hashable {
    let id: String
    let w: String
    let uk: String
    let us: String
    let zh: [Sense]
    let ex: [ExSentence]
    let col: [String]
    let fam: [String]
    let tip: String
    let lv: String
    let tp: String
    let syn: [String]?

    var level: Level { Level(rawValue: lv) ?? .b1 }
    var primary: Sense? { zh.first }
}

// MARK: - CEFR 等级

enum Level: String, Codable, CaseIterable, Identifiable, Comparable {
    case a1 = "A1", a2 = "A2", b1 = "B1", b2 = "B2", c1 = "C1", c2 = "C2"

    var id: String { rawValue }
    var label: String { rawValue }

    var rank: Int {
        switch self {
        case .a1: return 1
        case .a2: return 2
        case .b1: return 3
        case .b2: return 4
        case .c1: return 5
        case .c2: return 6
        }
    }

    static func < (l: Level, r: Level) -> Bool { l.rank < r.rank }

    var cn: String {
        switch self {
        case .a1: return "入门"
        case .a2: return "基础"
        case .b1: return "进阶"
        case .b2: return "中高"
        case .c1: return "高级"
        case .c2: return "精通"
        }
    }
}

// MARK: - 话题

enum Topic {
    static let cn: [String: String] = [
        "education": "教育", "work": "工作", "environment": "环境",
        "technology": "科技", "health": "健康", "society": "社会",
        "culture": "文化", "travel": "旅行", "food": "饮食",
        "thinking": "思维", "emotion": "情绪", "business": "商业",
        "science": "科学", "media": "媒体", "nature": "自然",
        "art": "艺术", "law": "法律", "sport": "运动", "daily": "日常",
    ]

    static func name(_ key: String) -> String { cn[key] ?? key }
}

// MARK: - 学习状态

struct CardState: Codable {
    var ef: Double = 2.5
    var reps: Int = 0
    var interval: Int = 0
    var due: Date = Date()
    var seen: Int = 0
    var lapses: Int = 0
    var lastGrade: Int = -1
    var firstAt: Date = Date()
    var lastAt: Date = Date()

    var isNew: Bool { seen == 0 }
}

// MARK: - SM-2 间隔复习

enum SM2 {
    /// grade: 0 忘记 / 3 模糊 / 4 记得 / 5 熟练
    static func next(_ s: CardState, grade: Int, now: Date = Date()) -> CardState {
        var s = s
        s.seen += 1
        s.lastGrade = grade
        s.lastAt = now
        if s.seen == 1 { s.firstAt = now }

        if grade < 3 {
            s.reps = 0
            s.interval = 1
            s.lapses += 1
        } else {
            s.reps += 1
            if s.reps == 1 {
                s.interval = 1
            } else if s.reps == 2 {
                s.interval = 6
            } else {
                s.interval = max(1, Int((Double(s.interval) * s.ef).rounded()))
            }
        }

        let q = Double(grade)
        s.ef = s.ef + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
        if s.ef < 1.3 { s.ef = 1.3 }
        if s.ef > 3.0 { s.ef = 3.0 }

        // 到期按自然日计算：一律归到目标日的 00:00，
        // 这样「明天复习」= 过了今晚 12 点，白天任何时候打开都能看到
        let cal = Calendar.current
        let target = cal.date(byAdding: .day, value: s.interval, to: now) ?? now
        s.due = cal.startOfDay(for: target)
        return s
    }

    static func gradeLabel(_ g: Int) -> (String, String) {
        switch g {
        case 0: return ("忘记", "arrow.counterclockwise")
        case 3: return ("模糊", "cloud")
        case 4: return ("记得", "checkmark")
        default: return ("熟练", "star.fill")
        }
    }
}
