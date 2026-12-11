import SwiftUI

// MARK: - 每日写作

struct WritingView: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var store: Store
    @EnvironmentObject var speech: Speech

    @State private var task: WritingTask?
    @State private var salt = 0
    @State private var text = ""
    @State private var report: WritingReport?
    @State private var showReport = false
    @State private var showHistory = false
    @State private var showStarters = false

    private var day: String { store.dayStamp }

    private var draftKey: String { "wb_writing_draft_\(day)_\(salt)" }

    private var wordCount: Int { WritingGrader.tokenize(text).count }

    private var todayEntry: WritingEntry? { store.writingEntry(day) }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                if lib.loading {
                    ProgressView("装载词库…")
                } else if let t = task {
                    content(t)
                } else {
                    emptyView
                }
            }
            .navigationTitle("每日写作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showHistory = true
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                    }
                }
            }
        }
        .sheet(isPresented: $showReport) {
            if let r = report, let t = task {
                WritingReportView(report: r, task: t, text: text)
                    .environmentObject(store)
                    .environmentObject(speech)
            }
        }
        .sheet(isPresented: $showHistory) {
            WritingHistoryView()
                .environmentObject(store)
                .environmentObject(lib)
                .environmentObject(speech)
        }
        .onAppear { boot() }
        .onChange(of: lib.loading) { _, isLoading in
            if !isLoading { boot() }
        }
        .onChange(of: store.dayStamp) { _, _ in
            salt = 0
            task = nil
            boot()
        }
        .onChange(of: text) { _, v in
            UserDefaults.standard.set(v, forKey: draftKey)
        }
    }

    // MARK: 主内容

    private func content(_ t: WritingTask) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                statusBar
                promptCard(t)
                editorCard(t)
                submitButton()
                if let e = todayEntry {
                    todayDoneCard(e)
                }
                pastLine
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var statusBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.tint)
            Text(store.writingStreak > 0 ? "连续写作 \(store.writingStreak) 天" : "第 1 天，开始写吧")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            if let e = todayEntry {
                Label("今天 \(e.best) 分", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.green)
            }
        }
        .padding(.horizontal, 2)
    }

    private func promptCard(_ t: WritingTask) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("今日题目")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentColor, in: Capsule())
                if !t.topic.isEmpty && t.topic != "general" {
                    Text(Topic.cn[t.topic] ?? t.topic)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(.tertiarySystemFill), in: Capsule())
                }
                Spacer()
                Button {
                    salt += 1
                    reseed()
                } label: {
                    Label("换一题", systemImage: "shuffle")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            Text(t.title)
                .font(.system(size: 18, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)

            Text(t.taskEN)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Text("必须用到这几个词")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)

            FlowRow(spacing: 8) {
                ForEach(t.targetWords.indices, id: \.self) { i in
                    targetChip(word: t.targetWords[i],
                               pos: i < t.targetPos.count ? t.targetPos[i] : "",
                               zh: i < t.targetZh.count ? t.targetZh[i] : "")
                }
            }

            if !t.starters.isEmpty {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { showStarters.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: showStarters ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                        Text("卡住了？看几个能直接用的句型")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)

                if showStarters {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(t.starters, id: \.self) { s in
                            Text("· \(s)")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "text.alignleft")
                    .font(.system(size: 11))
                Text("不少于 \(t.minWords) 词")
                    .font(.system(size: 12))
            }
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func targetChip(word: String, pos: String, zh: String) -> some View {
        HStack(spacing: 5) {
            Text(word)
                .font(.system(size: 14, weight: .semibold))
            if !pos.isEmpty {
                Text(pos)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.accentColor.opacity(0.12), in: Capsule())
        .overlay(Capsule().stroke(Color.accentColor.opacity(0.25), lineWidth: 1))
        .contentShape(Capsule())
        .onTapGesture {
            speech.say(word, accent: store.settings.accent)
            Haptics.tap()
        }
        .accessibilityHint(zh)
    }

    private func editorCard(_ t: WritingTask) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("你的作文")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(wordCount) / \(t.minWords) 词")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(wordCount >= t.minWords ? .green : .secondary)
            }

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text("用英文写，至少 \(t.minWords) 词。先把必须用的词放进去，再补充原因和例子。")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(.placeholderText))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 9)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $text)
                    .font(.system(size: 15))
                    .lineSpacing(4)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 240)
                    .textInputAutocapitalization(.sentences)
                    .autocorrectionDisabled(false)
            }
            .padding(10)
            .background(Color(.tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if !text.isEmpty {
                Button {
                    text = ""
                    Haptics.tap()
                } label: {
                    Label("清空重写", systemImage: "trash")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func submitButton() -> some View {
        Button {
            submit()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.bubble.fill")
                Text(wordCount < 6 ? "多写几句再交" : "提交批改")
            }
        }
        .buttonStyle(BigButtonStyle(color: wordCount < 6 ? Color(.systemGray3) : .accentColor))
        .disabled(wordCount < 6)
    }

    private func todayDoneCard(_ e: WritingEntry) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(scoreColor(e.best).opacity(0.15))
                    .frame(width: 44, height: 44)
                Text("\(e.best)")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(scoreColor(e.best))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("今天已经写过 \(e.attempts) 次")
                    .font(.system(size: 14, weight: .semibold))
                Text("最好成绩 \(e.best) 分，可以改一版再交，只记最高分")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var pastLine: some View {
        Button {
            showHistory = true
        } label: {
            HStack {
                Image(systemName: "books.vertical")
                Text(store.writingCount > 0 ? "往期作文 · \(store.writingCount) 篇" : "还没有往期作文")
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
            }
            .font(.system(size: 14))
            .foregroundStyle(.secondary)
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(store.writingCount == 0)
    }

    private var emptyView: some View {
        VStack(spacing: 14) {
            Image(systemName: "text.book.closed")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("先去学几个词")
                .font(.system(size: 17, weight: .semibold))
            Text("今天的题目会从你学过的词里出，学会几个再回来写。")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
    }

    // MARK: 动作

    private func boot() {
        guard !lib.loading, !lib.words.isEmpty else { return }
        if let t = task, t.day == day { return }

        let learned = store.learnedWords(from: lib)
        let fallback = Array(lib.levelWords(.a1).prefix(400))
        task = WritingDesk.makeTask(day: day, learned: learned, fallback: fallback, salt: salt)
        text = UserDefaults.standard.string(forKey: draftKey) ?? ""
    }

    private func reseed() {
        let learned = store.learnedWords(from: lib)
        let fallback = Array(lib.levelWords(.a1).prefix(400))
        withAnimation(.easeInOut(duration: 0.15)) {
            task = WritingDesk.makeTask(day: day, learned: learned, fallback: fallback, salt: salt)
        }
        text = UserDefaults.standard.string(forKey: draftKey) ?? ""
        showStarters = false
        Haptics.tap()
    }

    private func submit() {
        guard let task = task else { return }
        let r = WritingGrader.check(text, task: task, known: lib.knownForms())
        report = r
        showReport = true

        let e = WritingEntry(day: day, at: Date(), text: text, best: r.score,
                             attempts: 1, task: task)
        store.saveWriting(e)
        UserDefaults.standard.removeObject(forKey: draftKey)
        if r.score >= 75 { Haptics.success() } else { Haptics.tap() }
    }
}

// MARK: - 结果页

struct WritingReportView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var speech: Speech
    @Environment(\.dismiss) private var dismiss

    let report: WritingReport
    let task: WritingTask
    let text: String

    @State private var ring: CGFloat = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    scoreBlock
                    verdictCard
                    usageCard
                    breakdownCard
                    if !report.issues.isEmpty { issuesCard }
                    if !report.tips.isEmpty { tipsCard }
                    sourceCard
                    Color.clear.frame(height: 8)
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("批改结果")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                withAnimation(.easeOut(duration: 0.8)) {
                    ring = CGFloat(report.score) / 100
                }
            }
        }
    }

    private var scoreBlock: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: ring)
                    .stroke(scoreColor(report.score),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: -2) {
                    Text("\(report.score)")
                        .font(.system(size: 38, weight: .heavy, design: .rounded))
                        .foregroundStyle(scoreColor(report.score))
                    Text("/ 100")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 136, height: 136)
            .padding(.top, 6)

            Text(report.gradeText)
                .font(.system(size: 18, weight: .bold))
            Text("\(report.wordCount) 词 · \(report.sentenceCount) 句")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var verdictCard: some View {
        let c = offTopicColor(report.offTopic)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: offTopicIcon(report.offTopic))
                Text("是否跑题：\(report.offTopic.label)")
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(c)
            Text(report.offTopicNote)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(c.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var usageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("必用词覆盖")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("\(report.usedTargets.count)/\(task.targetWords.count)")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            FlowRow(spacing: 8) {
                ForEach(task.targetWords.indices, id: \.self) { i in
                    let w = task.targetWords[i]
                    let id = i < task.targets.count ? task.targets[i] : w
                    let ok = report.usedTargets.contains(id)
                    HStack(spacing: 4) {
                        Image(systemName: ok ? "checkmark.circle.fill" : "circle.dashed")
                            .font(.system(size: 11))
                        Text(w)
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(ok ? Color.green : Color.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background((ok ? Color.green : Color(.systemGray4)).opacity(0.12),
                                in: Capsule())
                    .onTapGesture { speech.say(w, accent: store.settings.accent) }
                }
            }
            if !report.missedTargets.isEmpty {
                Text("灰色的还没写进去。词都覆盖到，内容自然就贴题了。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var breakdownCard: some View {
        VStack(spacing: 12) {
            bar("必用词", report.usage, 30, .blue)
            bar("篇幅", report.length, 20, .teal)
            bar("语法", report.grammar, 30, .orange)
            bar("结构", report.structure, 20, .purple)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func bar(_ name: String, _ v: Int, _ maxV: Int, _ color: Color) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(name)
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Text("\(v)/\(maxV)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(.systemGray5))
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, g.size.width * CGFloat(v) / CGFloat(maxV)))
                }
            }
            .frame(height: 7)
        }
    }

    private var issuesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("逐条问题")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("\(report.issues.count) 条")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            ForEach(report.issues) { issue in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: issueIcon(issue.kind))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(issueColor(issue.kind))
                        Text(issue.name)
                            .font(.system(size: 13, weight: .semibold))
                        Spacer()
                        Text(issueKindLabel(issue.kind))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    if !issue.sample.isEmpty {
                        Text(issue.sample)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(issue.fix)
                        .font(.system(size: 12))
                        .foregroundStyle(.primary.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var tipsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("怎么改", systemImage: "lightbulb.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.yellow)
            ForEach(report.tips, id: \.self) { t in
                HStack(alignment: .top, spacing: 6) {
                    Text("·").foregroundStyle(.secondary)
                    Text(t)
                        .font(.system(size: 13))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var sourceCard: some View {
        DisclosureGroup {
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
        } label: {
            Text("看我这次的原文")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - 往期

struct WritingHistoryView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var lib: Library
    @EnvironmentObject var speech: Speech
    @Environment(\.dismiss) private var dismiss

    @State private var opened: WritingEntry?

    var body: some View {
        NavigationStack {
            Group {
                if store.writings.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "tray")
                            .font(.system(size: 40))
                            .foregroundStyle(.secondary)
                        Text("还没有往期作文")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(store.recentWritings(limit: 90)) { e in
                            Button {
                                opened = e
                            } label: {
                                HStack(spacing: 12) {
                                    Text("\(e.best)")
                                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                                        .foregroundStyle(scoreColor(e.best))
                                        .frame(width: 38, height: 38)
                                        .background(scoreColor(e.best).opacity(0.12),
                                                    in: Circle())
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(e.task.title)
                                            .font(.system(size: 14, weight: .medium))
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        Text("\(e.day) · \(WritingGrader.tokenize(e.text).count) 词")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 3)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("往期作文")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .sheet(item: $opened) { e in
            WritingReportView(
                report: WritingGrader.check(e.text, task: e.task, known: lib.knownForms()),
                task: e.task,
                text: e.text
            )
            .environmentObject(store)
            .environmentObject(speech)
        }
    }
}

// MARK: - 小工具

/// 自动换行的横向排列
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineH: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > maxW && x > 0 {
                x = 0
                y += lineH + spacing
                lineH = 0
            }
            x += size.width + spacing
            lineH = max(lineH, size.height)
        }
        return CGSize(width: maxW == .infinity ? x : maxW, height: y + lineH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineH: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += lineH + spacing
                lineH = 0
            }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineH = max(lineH, size.height)
        }
    }
}

func scoreColor(_ s: Int) -> Color {
    switch s {
    case 85...: return .green
    case 70..<85: return .blue
    case 55..<70: return .orange
    default: return .red
    }
}

func offTopicColor(_ o: OffTopic) -> Color {
    switch o {
    case .onTopic: return .green
    case .slightlyOff: return .orange
    case .offTopic: return .red
    case .tooShort: return .blue
    }
}

func offTopicIcon(_ o: OffTopic) -> String {
    switch o {
    case .onTopic: return "checkmark.seal.fill"
    case .slightlyOff: return "exclamationmark.triangle.fill"
    case .offTopic: return "xmark.octagon.fill"
    case .tooShort: return "ruler"
    }
}

func issueIcon(_ k: WritingIssue.Kind) -> String {
    switch k {
    case .grammar: return "exclamationmark.circle.fill"
    case .spelling: return "textformat.abc.dottedunderline"
    case .style: return "lightbulb"
    }
}

func issueColor(_ k: WritingIssue.Kind) -> Color {
    switch k {
    case .grammar: return .red
    case .spelling: return .purple
    case .style: return .orange
    }
}

func issueKindLabel(_ k: WritingIssue.Kind) -> String {
    switch k {
    case .grammar: return "语法"
    case .spelling: return "拼写"
    case .style: return "表达"
    }
}
