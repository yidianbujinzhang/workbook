import Foundation

/// 版本号统一出口：从 Bundle 读，读不到才用兜底常量。
/// 兜底值与 Info.plist 保持一致，由 scripts/bump_version.py 同时更新。
enum AppVersion {
    /// 营销版本号，如 1.1.0
    static var short: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? fallbackShort
    }

    /// 构建号，每次发版递增的整数
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
            ?? fallbackBuild
    }

    /// 展示用，只给版本号本身，如 1.1.0（不带括号、不带构建号）
    static var display: String {
        short
    }

    // 由脚本改写，保持与 Resources/Info.plist 同步
    static let fallbackShort = "1.2.0"
    static let fallbackBuild = "4"
}
