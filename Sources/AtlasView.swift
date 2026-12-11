import SwiftUI

struct AtlasView: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var store: Store

    @State private var q = ""
    @State private var level: Level?
    @State private var onlyFav = false
    @State private var onlyWrong = false
    @State private var topic: String?
    @State private var planMsg: String?
    @State private var showCount = 250

    private var topics: [(String, Int)] { lib.topicList() }

    private var source: [Word] {
        if onlyFav {
            return store.favs.compactMap { lib.word($0) }
                .sorted { $0.w.localizedStandardCompare($1.w) == .orderedAscending }
        }
        if onlyWrong {
            return store.wrongIDs().compactMap { lib.word($0) }
        }
        if let tp = topic {
            var pool = lib.topicWords(tp)
            if let lv = level {
                pool = pool.filter { $0.lv == lv.rawValue }
            }
            if !q.isEmpty {
                let key = q.lowercased()
                pool = pool.filter { w in
                    w.w.lowercased().contains(key) || w.zh.contains { $0.z.contains(key) }
                }
            }
            return pool
        }
        return lib.search(q, level: level)
    }

    private var shown: [Word] {
        Array(source.prefix(showCount))
    }

    var body: some View {
        NavigationStack {
            Group {
                if lib.loading {
                    ProgressView("装载词库…")
                } else if let e = lib.errorMessage {
                    Text(e).foregroundStyle(.red).padding()
                } else {
                    list
                }
            }
            .navigationTitle("词库")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "搜英文或中文释义")
            .onChange(of: q) { _, _ in showCount = 250 }
            .onChange(of: level) { _, _ in showCount = 250 }
            .onChange(of: onlyFav) { _, _ in showCount = 250 }
            .onChange(of: onlyWrong) { _, _ in showCount = 250 }
            .onChange(of: topic) { _, _ in showCount = 250; planMsg = nil }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    ForEach(shown) { w in
                        NavigationLink {
                            WordDetailView(word: w)
                        } label: {
                            row(w)
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 16)
                    }

                    if source.count > showCount {
                        Button {
                            showCount += 250
                        } label: {
                            Text("加载更多（剩余 \(source.count - showCount)）")
                                .font(.subheadline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                    }
                } header: {
                    header
                }
            }
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var header: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    favChip
                    wrongChip
                    levelChip(nil, "全部")
                    ForEach(Level.allCases) { lv in
                        levelChip(lv, lv.label)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
            topicRow
            if topic != nil {
                planButton
            }
            HStack {
                Text(modeText)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(rightText)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        .padding(.top, 4)
        .background(.bar)
    }

    private var modeText: String {
        if onlyFav { return "生词本 \(source.count) 词" }
        if onlyWrong { return "错词本 \(source.count) 词" }
        if let tp = topic { return "\(Topic.name(tp)) · \(source.count) 词" }
        if !q.isEmpty { return "找到 \(source.count) 个" }
        return "共 \(source.count) 词"
    }

    private var rightText: String {
        if onlyFav { return "只显示收藏" }
        if onlyWrong { return "按答错次数排" }
        if let lv = level { return "\(lv.label) · \(lv.cn)" }
        return "全部等级"
    }

    private var topicRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                topicChip(nil, "全部话题")
                ForEach(topics.indices, id: \.self) { i in
                    topicChip(topics[i].0, "\(Topic.name(topics[i].0)) \(topics[i].1)")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
    }

    private var planButton: some View {
        Button {
            guard let tp = topic else { return }
            var ids: [String] = []
            for w in lib.topicWords(tp) where store.state(w.id).seen == 0 {
                ids.append(w.id)
                if ids.count >= 20 { break }
            }
            let n = store.addPicks(ids)
            if n > 0 {
                planMsg = "已加入 \(n) 个词，回今日页开始学习"
                Haptics.success()
            } else {
                planMsg = "这个话题的词都学过了"
                Haptics.tap()
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "pin.fill")
                Text(planMsg ?? "把这个话题的词加入今日计划（最多 20 个）")
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.orange)
        }
        .buttonStyle(.plain)
    }

    private func topicChip(_ tp: String?, _ title: String) -> some View {
        let on = (topic == tp)
        return Button {
            withAnimation(.easeOut(duration: 0.15)) {
                topic = tp
                onlyFav = false
                onlyWrong = false
            }
            Haptics.tap()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: on ? .bold : .regular))
                .foregroundStyle(on ? Color.white : Color.secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(on ? Color.purple : Color(.tertiarySystemFill), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var wrongChip: some View {
        Button {
            withAnimation(.easeOut(duration: 0.15)) {
                onlyWrong.toggle()
                onlyFav = false
            }
            Haptics.tap()
        } label: {
            Text(store.wrongCount > 0 ? "✗ 错词本 \(store.wrongCount)" : "✗ 错词本")
                .font(.system(size: 13, weight: onlyWrong ? .bold : .medium))
                .foregroundStyle(onlyWrong ? Color.white : Color.primary)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(onlyWrong ? Color.red : Color(.tertiarySystemFill),
                            in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var favChip: some View {
        Button {
            withAnimation(.easeOut(duration: 0.15)) {
                onlyFav.toggle()
                onlyWrong = false
            }
            Haptics.tap()
        } label: {
            Text(store.favCount > 0 ? "★ 生词本 \(store.favCount)" : "★ 生词本")
                .font(.system(size: 13, weight: onlyFav ? .bold : .medium))
                .foregroundStyle(onlyFav ? Color.white : Color.primary)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(onlyFav ? Color.orange : Color(.tertiarySystemFill),
                            in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func levelChip(_ lv: Level?, _ title: String) -> some View {
        let on = !onlyFav && !onlyWrong && level == lv
        let color = lv.map { LevelColor.of($0) } ?? .accentColor
        return Button {
            withAnimation(.easeOut(duration: 0.15)) {
                onlyFav = false
                onlyWrong = false
                level = lv
            }
            Haptics.tap()
        } label: {
            Text(title)
                .font(.system(size: 13, weight: on ? .bold : .medium))
                .foregroundStyle(on ? .white : .primary)
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(on ? color : Color(.tertiarySystemFill),
                            in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func row(_ w: Word) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(w.w)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                    if store.state(w.id).seen > 0 {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.green)
                    }
                }
                if let s = w.primary {
                    Text((s.p.isEmpty ? "" : s.p + " ") + s.z)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if store.isFav(w.id) {
                Image(systemName: "star.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.yellow)
            }
            if store.isPicked(w.id) {
                Image(systemName: "pin.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }
            if let n = store.wrongs[w.id] {
                Text("✗\(n)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.red)
            }
            LevelBadge(level: w.level)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - 词条详情

struct WordDetailView: View {
    let word: Word
    @EnvironmentObject var store: Store
    @EnvironmentObject var speech: Speech
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                senses
                grammar
                if !word.col.isEmpty { collocations }
                if !word.fam.isEmpty { family }
                if !word.ex.isEmpty { examples }
                tips
                status
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(word.w)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    store.toggleFav(word.id)
                    Haptics.tap()
                } label: {
                    Image(systemName: store.isFav(word.id) ? "star.fill" : "star")
                }
                Button {
                    store.togglePick(word.id)
                    Haptics.tap()
                } label: {
                    Image(systemName: store.isPicked(word.id) ? "pin.fill" : "pin")
                }
            }
        }
        .onAppear {
            if store.settings.autoSpeak {
                speech.say(word.w, accent: store.settings.accent)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                LevelBadge(level: word.level)
                Chip(text: Topic.name(word.tp))
            }
            Text(word.w)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .textSelection(.enabled)

            HStack(spacing: 8) {
                speakChip("美", "/\(word.us)/", "us")
                speakChip("英", "/\(word.uk)/", "uk")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func speakChip(_ tag: String, _ phone: String, _ accent: String) -> some View {
        Button {
            speech.say(word.w, accent: accent)
            Haptics.tap()
        } label: {
            HStack(spacing: 4) {
                Text(tag).font(.system(size: 11, weight: .bold))
                Text(phone.isEmpty || phone == "//" ? "—" : phone)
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

    private var senses: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("释义")
            ForEach(word.zh) { s in
                HStack(alignment: .top, spacing: 7) {
                    Text(s.p)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.tint)
                        .frame(width: 36, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.z).font(.system(size: 16))
                        if !s.e.isEmpty {
                            Text(s.e)
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var grammar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                sectionTitle("用法 · 语法")
                Spacer()
                ForEach(Grammar.tags(for: word), id: \.self) { t in
                    Text(t)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.13), in: Capsule())
                }
            }

            let fs = Grammar.forms(for: word)
            if !fs.isEmpty {
                VStack(spacing: 0) {
                    ForEach(fs) { f in
                        HStack(spacing: 8) {
                            Text(f.label)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .frame(width: 82, alignment: .leading)
                            Text(f.value)
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                            Spacer()
                        }
                        .padding(.vertical, 5)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 3)
                .background(Color(.tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }

            if !word.tip.isEmpty {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.yellow)
                    Text(word.tip)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.yellow.opacity(0.10),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private var collocations: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("常用搭配")
            ForEach(word.col, id: \.self) { c in
                let p = c.components(separatedBy: "｜")
                HStack(alignment: .top, spacing: 8) {
                    Text(p.first ?? c).font(.system(size: 14, weight: .medium))
                    if p.count > 1 {
                        Text(p[1]).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }
    }

    private var family: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("词族")
            ForEach(word.fam, id: \.self) { f in
                Text(f).font(.system(size: 14))
            }
        }
    }

    private var examples: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("例句")
            ForEach(word.ex) { ex in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .top) {
                        Text(ex.e).font(.system(size: 15)).italic()
                        Spacer(minLength: 8)
                        Button {
                            speech.say(ex.e, accent: store.settings.accent)
                        } label: {
                            Image(systemName: "play.circle.fill")
                                .foregroundStyle(.tint)
                        }
                        .buttonStyle(.plain)
                    }
                    if !ex.z.isEmpty {
                        Text(ex.z).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    @ViewBuilder private var tips: some View {
        if let syn = word.syn, !syn.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                sectionTitle("近义词")
                Text(syn.joined(separator: " · "))
                    .font(.system(size: 14))
            }
        }
    }

    private var status: some View {
        let s = store.state(word.id)
        return VStack(alignment: .leading, spacing: 8) {
            sectionTitle("学习记录")
            if store.isPicked(word.id) {
                Label("已加入今日计划，下次开始学习时优先出现", systemImage: "pin.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
            }
            if store.isFav(word.id) {
                Label("已在生词本", systemImage: "star.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.yellow)
            }
            if let n = store.wrongs[word.id] {
                Label("错词本中（答错 \(n) 次），答对会逐次抵扣", systemImage: "xmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }
            if s.seen == 0 {
                Text("还没学过").font(.system(size: 14)).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 16) {
                    infoItem("已学", "\(s.seen) 次")
                    infoItem("间隔", "\(s.interval) 天")
                    infoItem("次数", "\(s.reps)")
                }
                Text("下次复习：\(s.due.formatted(date: .abbreviated, time: .omitted))")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func infoItem(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.system(size: 15, weight: .semibold, design: .rounded))
            Text(t).font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }

    private func sectionTitle(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
    }
}
