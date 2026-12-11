import SwiftUI
import Foundation

/// 学习统计：累计数据、复习压力预测、近 30 天曲线、等级进度
struct StatsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var lib: Library

    // MARK: 数据源

    private var month: [(String, Int)] { store.recent(30) }

    private var monthMax: Int {
        var m = 1
        for item in month where item.1 > m { m = item.1 }
        return m
    }

    private var monthTotal: Int {
        var t = 0
        for item in month { t += item.1 }
        return t
    }

    private var monthActive: Int {
        var n = 0
        for item in month where item.1 > 0 { n += 1 }
        return n
    }

    private var forecast: [(String, Int)] { store.dueForecast(7) }

    private var forecastMax: Int {
        var m = 1
        for item in forecast where item.1 > m { m = item.1 }
        return m
    }

    private var forecastTotal: Int {
        var t = 0
        for item in forecast { t += item.1 }
        return t
    }

    private var levels: [(Level, Int, Int)] { store.levelProgress(lib) }

    private var accuracyText: String {
        String(format: "%.0f%%", store.stats.accuracy * 100)
    }

    // MARK: 界面

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                overviewCard
                forecastCard
                monthCard
                levelCard
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("学习统计")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var overviewCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                StatBox(value: "\(store.stats.total)", title: "累计答题", tint: .blue)
                StatBox(value: accuracyText, title: "正确率", tint: .green)
            }
            HStack(spacing: 10) {
                StatBox(value: String(format: "%.1f", store.avgPerDay), title: "日均学习", tint: .orange)
                StatBox(value: "\(store.stats.forgets)", title: "答错次数", tint: .red)
            }
            HStack(spacing: 10) {
                StatBox(value: "\(store.learnedCount)", title: "已学词数", tint: .purple)
                StatBox(value: "\(store.masteredCount)", title: "已掌握", tint: .teal)
            }
        }
    }

    // MARK: 复习压力

    private var forecastCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            cardTitle("未来 7 天复习压力", sub: "共 \(forecastTotal) 个到期")
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(forecast.indices, id: \.self) { i in
                    forecastBar(label: forecast[i].0, value: forecast[i].1)
                }
            }
            .frame(height: 116)
            Text("今天这一格包含已逾期没复习的词。柱子越高说明那天越忙，可以提前一天分散掉。")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func forecastBar(label: String, value v: Int) -> some View {
        let h = 10 + CGFloat(v) / CGFloat(forecastMax) * 56
        return VStack(spacing: 4) {
            Text("\(v)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(v > 0 ? Color.primary : Color.secondary)
                .monospacedDigit()
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(v == 0 ? Color(.tertiarySystemFill) : Color.orange.opacity(0.82))
                .frame(height: v == 0 ? 8 : h)
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 近 30 天

    private var monthCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            cardTitle("近 30 天", sub: "合计 \(monthTotal) 个 · 有 \(monthActive) 天在学")
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(month.indices, id: \.self) { i in
                    monthBar(month[i].1)
                }
            }
            .frame(height: 70)
            HStack {
                Text("30 天前")
                Spacer()
                Text("今天")
            }
            .font(.system(size: 9))
            .foregroundStyle(.tertiary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func monthBar(_ v: Int) -> some View {
        let h = 6 + CGFloat(v) / CGFloat(monthMax) * 54
        return RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(v == 0 ? Color(.tertiarySystemFill) : Color.green.opacity(0.85))
            .frame(height: v == 0 ? 6 : h)
            .frame(maxWidth: .infinity)
    }

    // MARK: 等级进度

    private var levelCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardTitle("等级进度", sub: "按 CEFR 分级统计已学")
            ForEach(levels.indices, id: \.self) { i in
                levelRow(levels[i].0, levels[i].1, levels[i].2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func levelRow(_ lv: Level, _ learned: Int, _ total: Int) -> some View {
        let ratio = total == 0 ? 0.0 : Double(learned) / Double(total)
        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                LevelBadge(level: lv)
                Text(lv.cn)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(learned) / \(total)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Text(String(format: "%.0f%%", ratio * 100))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(LevelColor.of(lv))
                    .monospacedDigit()
                    .frame(width: 38, alignment: .trailing)
            }
            ProgressView(value: ratio)
                .tint(LevelColor.of(lv))
        }
    }

    private func cardTitle(_ t: String, sub: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(t)
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            Text(sub)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}
