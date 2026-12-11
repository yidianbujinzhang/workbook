import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct MeView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var lib: Library
    @State private var confirmReset = false
    @State private var confirmClearWrongs = false
    @State private var showShare = false
    @State private var shareURL: URL?
    @State private var showImporter = false
    @State private var backupMsg: String?

    var body: some View {
        NavigationStack {
            List {
                overview
                heatmap
                statsLink
                settingsSection
                remindSection
                dataSection
                backupSection
                signSection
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
                Text("进度、复习计划、连续天数、作文都会删掉，不能恢复。")
            }
            .confirmationDialog("确定清空错词本？",
                                isPresented: $confirmClearWrongs,
                                titleVisibility: .visible) {
                Button("清空错词本", role: .destructive) {
                    store.clearAllWrongs()
                    Haptics.warn()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只清错词本，学习记录和其他进度都保留。")
            }
        }
    }

    // MARK: 统计入口

    private var statsLink: some View {
        Section {
            NavigationLink {
                StatsView()
            } label: {
                HStack {
                    Label("学习统计", systemImage: "chart.bar.xaxis")
                    Spacer()
                    Text("正确率 \(accuracyText)")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var accuracyText: String {
        let a = store.stats.accuracy
        return String(format: "%.0f%%", a * 100)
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
                        .foregroundStyle(.tint)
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

            Picker("卡片方向", selection: Binding(
                get: { store.settings.cardDirection },
                set: { store.settings.cardDirection = $0; store.saveSettings() }
            )) {
                Text("英→中").tag("e2c")
                Text("中→英").tag("c2e")
            }
            .pickerStyle(.segmented)

            Stepper(value: Binding(
                get: { store.settings.reviewLimit },
                set: { store.settings.reviewLimit = $0; store.saveSettings() }
            ), in: 20...400, step: 20) {
                HStack {
                    Text("每日复习上限")
                    Spacer()
                    Text("\(store.settings.reviewLimit)")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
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
            HStack {
                Label("错词本", systemImage: "xmark.circle.fill")
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(store.wrongCount) 词")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Button(role: .destructive) {
                confirmClearWrongs = true
            } label: {
                Text("清空错词本")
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

    // MARK: 提醒

    private var remindSection: some View {
        Section("每日提醒") {
            Toggle(isOn: Binding(
                get: { store.settings.remindOn },
                set: { on in
                    store.settings.remindOn = on
                    store.saveSettings()
                    if on {
                        Notifier.request { granted in
                            if granted {
                                Notifier.schedule(hour: store.settings.remindHour,
                                                  minute: store.settings.remindMinute,
                                                  due: store.dueCount)
                            } else {
                                store.settings.remindOn = false
                                store.saveSettings()
                                backupMsg = "系统没有允许通知，去设置里打开"
                            }
                        }
                    } else {
                        Notifier.cancel()
                    }
                }
            )) {
                Text("每天提醒我复习")
            }

            if store.settings.remindOn {
                DatePicker("提醒时间", selection: Binding(
                    get: {
                        Calendar.current.date(
                            bySettingHour: store.settings.remindHour,
                            minute: store.settings.remindMinute,
                            second: 0, of: Date()) ?? Date()
                    },
                    set: { d in
                        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                        store.settings.remindHour = c.hour ?? 20
                        store.settings.remindMinute = c.minute ?? 0
                        store.saveSettings()
                        Notifier.schedule(hour: store.settings.remindHour,
                                          minute: store.settings.remindMinute,
                                          due: store.dueCount)
                    }
                ), displayedComponents: .hourAndMinute)
            }
        }
    }

    // MARK: 备份

    private var backupSection: some View {
        Section("备份") {
            Button {
                if let u = store.exportBackup() {
                    shareURL = u
                    showShare = true
                    backupMsg = nil
                } else {
                    backupMsg = "导出失败，稍后再试"
                }
            } label: {
                Label("导出进度", systemImage: "square.and.arrow.up")
            }

            Button {
                showImporter = true
            } label: {
                Label("导入进度", systemImage: "square.and.arrow.down")
            }

            if let m = backupMsg {
                Text(m)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .sheet(isPresented: $showShare) {
            if let u = shareURL {
                ShareSheet(items: [u])
            }
        }
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [.json],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let u = urls.first, store.importBackup(from: u) {
                    backupMsg = "导入成功，共 \(store.learnedCount) 个词的学习记录"
                    Haptics.success()
                } else {
                    backupMsg = "导入失败：文件格式不对"
                    Haptics.warn()
                }
            case .failure(let e):
                backupMsg = "导入失败：\(e.localizedDescription)"
            }
        }
    }

    // MARK: 签名有效期

    private var signSection: some View {
        Section("签名有效期") {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Signing.daysLeft())")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(signColor)
                    Text("天")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(Signing.expiry().estimated ? "估算" : "证书实际到期")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                ProgressView(value: Signing.usedRatio())
                    .tint(signColor)
                Text("到期时间：\(Signing.expiryText())")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Text("过期后 App 打不开，用 Sideloadly 重新签一次即可，进度不会丢。别先删 App。")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
        }
    }

    private var signColor: Color {
        let d = Signing.daysLeft()
        if d <= 1 { return .red }
        if d <= 3 { return .orange }
        return .green
    }

    // MARK: 关于

    private var aboutSection: some View {
        Section("关于") {
            HStack {
                Text("版本")
                Spacer()
                Text(AppVersion.display)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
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

// MARK: - 系统分享面板

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
