import SwiftUI
import UIKit

struct MeView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var lib: Library
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            List {
                overview
                heatmap
                settingsSection
                dataSection
                aboutSection
            }
            .navigationTitle("我的")
            .confirmationDialog("确定清空所有学习记录？",
                                isPresented: $confirmReset,
                                titleVisibility: .visible) {
                Button("清空", role: .destructive) {
                    store.resetAll()
                    Haptics.warn()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("进度、复习计划、连续天数会全部删掉，不能恢复。")
            }
        }
    }

    // MARK: 概览

    private var overview: some View {
        Section {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    StatBox(value: "\(store.learnedCount)", title: "已学", tint: .blue)
                    StatBox(value: "\(store.masteredCount)", title: "已掌握", tint: .green)
                }
                HStack(spacing: 10) {
                    StatBox(value: "\(store.dueCount)", title: "待复习", tint: .orange)
                    StatBox(value: "\(store.streak)", title: "连续天数", tint: .pink)
                }
                HStack {
                    Text("词库总量")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(lib.words.count) 词 · 已学 \(percentLearned)%")
                        .font(.system(size: 13, weight: .medium))
                }
            }
            .padding(.vertical, 6)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .listRowBackground(Color.clear)
        }
    }

    private var percentLearned: Int {
        guard lib.words.count > 0 else { return 0 }
        return Int(Double(store.learnedCount) / Double(lib.words.count) * 100)
    }

    // MARK: 热力图

    private var heatData: [(String, Int)] { store.recent(14) }

    private var heatMax: Int { max(heatData.map { $0.1 }.max() ?? 1, 1) }

    private var heatmap: some View {
        Section("最近 14 天") {
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(heatData.indices, id: \.self) { i in
                    heatBar(key: heatData[i].0, value: heatData[i].1)
                }
            }
            .padding(.vertical, 8)
        }
    }

    private func heatBar(key: String, value v: Int) -> some View {
        let h = 8 + CGFloat(v) / CGFloat(heatMax) * 34
        return VStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(v == 0 ? Color(.tertiarySystemFill) : Color.green.opacity(0.75))
                .frame(height: v == 0 ? 8 : h)
            Text(dayLabel(key))
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private func dayLabel(_ key: String) -> String {
        let parts = key.split(separator: "-")
        return parts.count == 3 ? String(Int(parts[2]) ?? 0) : ""
    }

    // MARK: 设置

    private var settingsSection: some View {
        Section("学习设置") {
            HStack {
                Text("每日新词")
                Spacer()
                Button {
                    stepDaily(-1)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                TextField("15", value: Binding(
                    get: { store.settings.dailyNew },
                    set: { v in
                        store.settings.dailyNew = min(200, max(1, v))
                        store.saveSettings()
                    }
                ), format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .monospacedDigit()
                .frame(width: 54)

                Button {
                    stepDaily(1)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.accentColor)
                }
                .buttonStyle(.plain)
            }

            Picker("起始等级", selection: Binding(
                get: { store.settings.startLevel },
                set: { store.settings.startLevel = $0; store.saveSettings() }
            )) {
                ForEach(Level.allCases) { lv in
                    Text("\(lv.label) · \(lv.cn)").tag(lv.rawValue)
                }
            }

            Picker("发音口音", selection: Binding(
                get: { store.settings.accent },
                set: { store.settings.accent = $0; store.saveSettings() }
            )) {
                Text("美式").tag("us")
                Text("英式").tag("uk")
            }
            .pickerStyle(.segmented)

            Toggle(isOn: Binding(
                get: { store.settings.autoSpeak },
                set: { store.settings.autoSpeak = $0; store.saveSettings() }
            )) {
                Text("显示答案时自动发音")
            }

            Toggle(isOn: Binding(
                get: { store.settings.showEN },
                set: { store.settings.showEN = $0; store.saveSettings() }
            )) {
                Text("显示英文释义")
            }
        }
    }

    // MARK: 数据

    private var dataSection: some View {
        Section("数据") {
            HStack {
                Label("生词本", systemImage: "star.fill")
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(store.favCount) 词")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            HStack {
                Label("今日计划", systemImage: "pin.fill")
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(store.pickCount) 词")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Button(role: .destructive) {
                confirmReset = true
            } label: {
                Text("清空学习记录")
            }
        }
    }

    private func stepDaily(_ d: Int) {
        store.settings.dailyNew = min(200, max(1, store.settings.dailyNew + d))
        store.saveSettings()
    }

    // MARK: 关于

    private var aboutSection: some View {
        Section("关于") {
            HStack {
                Text("版本")
                Spacer()
                Text("1.0.0").foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("词库来源")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Text("词光 Word Atlas（designfuchen/word-atlas）\n代码 MIT，词库与例句 CC BY 4.0\n共 7298 词，CEFR A1–C2")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
            HStack {
                Text("发音")
                Spacer()
                Text("系统 TTS（离线）").foregroundStyle(.secondary)
            }
            HStack {
                Text("复习算法")
                Spacer()
                Text("SM-2 间隔重复").foregroundStyle(.secondary)
            }
        }
    }
}
