import SwiftUI

/// 自由学习：按 CEFR 等级自由翻词，不占每日队列、不强行安排复习。
/// 想正式记下来就点「标记已学」，会按 SM-2 排进复习。
struct FreeView: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var store: Store
    @EnvironmentObject var speech: Speech

    @State private var level: Level = .a1
    @State private var onlyNew = false
    @State private var shuffled = false
    @State private var ids: [String] = []
    @State private var index = 0
    @State private var seed = 1
    @State private var msg: String?
    @State private var booted = false

    // MARK: 派生数据

    private var current: Word? {
        guard index >= 0 && index < ids.count else { return nil }
        return lib.word(ids[index])
    }

    private var levelTotal: Int { lib.levelWords(level).count }

    private var levelLearned: Int {
        var n = 0
        for w in lib.levelWords(level) where store.state(w.id).seen > 0 {
            n += 1
        }
        return n
    }

    // MARK: 界面

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                if lib.loading {
                    ProgressView("装载词库…")
                } else {
                    VStack(spacing: 0) {
                        levelBar
                        progressLine
                        if let w = current {
                            ScrollView {
                                card(w)
                                    .padding(16)
                            }
                            navBar
                        } else {
                            emptyView
                        }
                    }
                }
            }
            .navigationTitle("自由学习")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            if !booted {
                booted = true
                level = Level(rawValue: store.settings.startLevel) ?? .a1
                rebuild(restore: true)
            }
        }
        .onChange(of: lib.loading) { _, isLoading in
            if !isLoading { rebuild(restore: true) }
        }
        .onChange(of: level) { _, _ in
            msg = nil
            rebuild(restore: true)
        }
        .onChange(of: onlyNew) { _, _ in
            msg = nil
            rebuild(restore: false)
        }
        .onChange(of: shuffled) { _, _ in
            msg = nil
            rebuild(restore: false)
        }
    }

    // MARK: 顶部筛选

    private var levelBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Level.allCases) { lv in
                    levelChip(lv)
                }
                toggleChip("只看未学", on: onlyNew) {
                    onlyNew.toggle()
                    Haptics.tap()
                }
                toggleChip("随机顺序", on: shuffled) {
                    seed += 1
                    shuffled.toggle()
                    Haptics.tap()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
        }
        .background(.bar)
    }

    private func levelChip(_ lv: Level) -> some View {
        let on = (level == lv)
        return Button {
            level = lv
            Haptics.tap()
        } label: {
            Text(lv.label)
                .font(.system(size: 13, weight: on ? .bold : .medium))
                .foregroundStyle(on ? Color.white : Color.primary)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(on ? LevelColor.of(lv) : Color(.tertiarySystemFill),
                            in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func toggleChip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: on ? .bold : .regular))
                .foregroundStyle(on ? Color.white : Color.secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(on ? Color.accentColor : Color(.tertiarySystemFill), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var progressLine: some View {
        HStack(spacing: 8) {
            Text(ids.isEmpty ? "没有词" : "第 \(index + 1) / \(ids.count) 个")
                .monospacedDigit()
            if let m = msg {
                Text("· \(m)")
                    .foregroundStyle(.orange)
                    .lineLimit(1)
            }
            Spacer()
            Text("\(level.label) 已学 \(levelLearned)/\(levelTotal)")
                .monospacedDigit()
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    // MARK: 卡片

    private func card(_ w: Word) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            headRow(w)
            Text(w.w)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .textSelection(.enabled)
                .minimumScaleFactor(0.55)
                .lineLimit(2)
            speakRow(w)
            Divider()
            senses(w)
            if !w.tip.isEmpty { tip(w) }
            if !w.col.isEmpty { collocations(w) }
            if let ex = w.ex.first { example(ex) }
            if let syn = w.syn, !syn.isEmpty { synonyms(syn) }
            actionRow(w)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func headRow(_ w: Word) -> some View {
        HStack(spacing: 8) {
            LevelBadge(level: w.level)
            Chip(text: Topic.name(w.tp))
            Spacer()
            if store.isFav(w.id) {
                Image(systemName: "star.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.yellow)
            }
            if store.isPicked(w.id) {
                Image(systemName: "pin.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
            }
            if store.state(w.id).seen > 0 {
                Text("已学 \(store.state(w.id).seen) 次")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func speakRow(_ w: Word) -> some View {
        HStack(spacing: 8) {
            speakChip("美", w.us, "us", w.w)
            speakChip("英", w.uk, "uk", w.w)
            Button {
                speech.say(w.w, accent: store.settings.accent, slow: true)
            } label: {
                Image(systemName: "tortoise.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(7)
                    .background(Color(.tertiarySystemFill), in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func speakChip(_ tag: String, _ phone: String, _ accent: String,
                           _ word: String) -> some View {
        Button {
            speech.say(word, accent: accent)
            Haptics.tap()
        } label: {
            HStack(spacing: 4) {
                Text(tag).font(.system(size: 11, weight: .bold))
                Text(phone.isEmpty ? "—" : "/\(phone)/")
                    .font(.system(size: 13))
                Image(systemName: "speaker.wave.1.fill").font(.system(size: 10))
            }
            .foregroundStyle(.tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.accentColor.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func senses(_ w: Word) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(w.zh) { s in
                HStack(alignment: .top, spacing: 7) {
                    Text(s.p)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.tint)
                        .frame(width: 36, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.z).font(.system(size: 17))
                        if store.settings.showEN && !s.e.isEmpty {
                            Text(s.e)
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func tip(_ w: Word) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 12))
                .foregroundStyle(.yellow)
            Text(w.tip)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.yellow.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func collocations(_ w: Word) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("常用搭配")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            ForEach(w.col.prefix(4), id: \.self) { c in
                let parts = c.components(separatedBy: "｜")
                HStack(alignment: .top, spacing: 8) {
                    Text(parts.first ?? c)
                        .font(.system(size: 14, weight: .medium))
                    if parts.count > 1 {
                        Text(parts[1])
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func example(_ ex: ExSentence) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("例句")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    speech.say(ex.e, accent: store.settings.accent)
                } label: {
                    Image(systemName: "play.circle.fill")
                        .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
            Text(ex.e)
                .font(.system(size: 15))
                .italic()
                .fixedSize(horizontal: false, vertical: true)
            if !ex.z.isEmpty {
                Text(ex.z)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemFill),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func synonyms(_ syn: [String]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("近义词")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(syn.joined(separator: " · "))
                .font(.system(size: 14))
        }
    }

    private func actionRow(_ w: Word) -> some View {
        HStack(spacing: 8) {
            Button {
                markLearned(w)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                    Text("标记已学")
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.green.opacity(0.85),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                store.toggleFav(w.id)
                Haptics.tap()
            } label: {
                Image(systemName: store.isFav(w.id) ? "star.fill" : "star")
                    .font(.system(size: 16))
                    .foregroundStyle(store.isFav(w.id) ? Color.yellow : Color.secondary)
                    .frame(width: 44, height: 38)
                    .background(Color(.tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                store.togglePick(w.id)
                Haptics.tap()
            } label: {
                Image(systemName: store.isPicked(w.id) ? "pin.fill" : "pin")
                    .font(.system(size: 16))
                    .foregroundStyle(store.isPicked(w.id) ? Color.orange : Color.secondary)
                    .frame(width: 44, height: 38)
                    .background(Color(.tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: 底部导航

    private var navBar: some View {
        HStack(spacing: 10) {
            navButton("上一个", "chevron.left", enabled: index > 0) {
                step(-1)
            }
            navButton("随机", "dice", enabled: ids.count > 1) {
                jumpRandom()
            }
            navButton("下一个", "chevron.right", enabled: index + 1 < ids.count) {
                step(1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    private func navButton(_ title: String, _ icon: String, enabled: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if icon == "chevron.left" {
                    Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                }
                Text(title).font(.system(size: 14, weight: .medium))
                if icon != "chevron.left" {
                    Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                }
            }
            .foregroundStyle(enabled ? Color.primary : Color.secondary.opacity(0.5))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var emptyView: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(onlyNew ? "这个等级的词都学过了" : "这个等级没有词")
                .foregroundStyle(.secondary)
            if onlyNew {
                Text("关掉「只看未学」可以继续翻")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
    }

    // MARK: 逻辑

    private func rebuild(restore: Bool) {
        var ws = lib.levelWords(level)
        if onlyNew {
            ws = ws.filter { store.state($0.id).seen == 0 }
        }
        if shuffled {
            let s = seed
            ws = ws.sorted { a, b in hash(a.id, s) < hash(b.id, s) }
        }
        ids = ws.map { $0.id }
        if restore {
            let saved = store.settings.freePos[level.rawValue] ?? 0
            index = clamp(saved)
        } else {
            index = clamp(index)
        }
    }

    private func clamp(_ i: Int) -> Int {
        if ids.isEmpty { return 0 }
        return min(max(i, 0), ids.count - 1)
    }

    /// 稳定哈希：同一个 seed 下顺序不变，body 重算也不会乱跳
    private func hash(_ s: String, _ salt: Int) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 {
            h = (h ^ UInt64(b)) &* 0x100000001b3
        }
        return h &+ UInt64(salt)
    }

    private func step(_ d: Int) {
        index = clamp(index + d)
        savePos()
        speech.stop()
        Haptics.tap()
    }

    private func jumpRandom() {
        guard ids.count > 1 else { return }
        var n = Int.random(in: 0..<ids.count)
        if n == index { n = (n + 1) % ids.count }
        index = n
        savePos()
        speech.stop()
        Haptics.tap()
    }

    private func savePos() {
        store.settings.freePos[level.rawValue] = index
        store.saveSettings()
    }

    private func markLearned(_ w: Word) {
        store.record(w.id, grade: 4)
        msg = "已记下，明天进复习"
        Haptics.success()
        speech.stop()
        if onlyNew {
            // 这个词从「只看未学」里消失，index 自然落到下一个
            rebuild(restore: false)
        } else {
            index = clamp(index + 1)
        }
        savePos()
    }
}
