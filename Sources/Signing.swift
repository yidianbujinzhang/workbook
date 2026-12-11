import Foundation

/// 自签证书有效期：优先读 ipa 内嵌的 mobileprovision，读不到就按首次启动 + 7 天估算
enum Signing {

    private static let firstKey = "wordbook.signing.firstLaunch"
    private static let days: Double = 7
    private static var cache: (date: Date, estimated: Bool)?

    static func firstLaunch() -> Date {
        let d = UserDefaults.standard
        if let t = d.object(forKey: firstKey) as? Date { return t }
        let now = Date()
        d.set(now, forKey: firstKey)
        return now
    }

    /// 从 embedded.mobileprovision 里取真实的 ExpirationDate
    static func provisionExpiry() -> Date? {
        guard let path = Bundle.main.path(forResource: "embedded", ofType: "mobileprovision"),
              let data = FileManager.default.contents(atPath: path),
              let text = String(data: data, encoding: .isoLatin1),
              let head = text.range(of: "<?xml"),
              let tail = text.range(of: "</plist>", options: [], range: head.lowerBound..<text.endIndex)
        else { return nil }

        let plist = String(text[head.lowerBound..<tail.upperBound])
        guard let pd = plist.data(using: .isoLatin1),
              let obj = try? PropertyListSerialization.propertyList(from: pd, options: [], format: nil),
              let dict = obj as? [String: Any],
              let exp = dict["ExpirationDate"] as? Date
        else { return nil }

        let y = Calendar.current.component(.year, from: exp)
        return (y > 2000 && y < 2100) ? exp : nil
    }

    /// 返回（到期时间, 是否为估算值）。只解析一次，避免每次刷新界面都读文件
    static func expiry() -> (date: Date, estimated: Bool) {
        if let c = cache { return c }
        let result: (date: Date, estimated: Bool)
        if let real = provisionExpiry() {
            result = (date: real, estimated: false)
        } else {
            result = (date: firstLaunch().addingTimeInterval(days * 86400), estimated: true)
        }
        cache = result
        return result
    }

    static func daysLeft() -> Int {
        let left = expiry().date.timeIntervalSinceNow
        if left <= 0 { return 0 }
        return Int(ceil(left / 86400))
    }

    /// 0 = 刚签，1 = 已过期
    static func usedRatio() -> Double {
        let e = expiry()
        let start = e.estimated ? firstLaunch() : e.date.addingTimeInterval(-days * 86400)
        let total = e.date.timeIntervalSince(start)
        guard total > 0 else { return 1 }
        let r = 1 - e.date.timeIntervalSinceNow / total
        return min(max(r, 0), 1)
    }

    static func expiryText() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy年M月d日 HH:mm"
        return f.string(from: expiry().date)
    }
}
