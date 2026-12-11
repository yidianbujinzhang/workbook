import SwiftUI

struct TodayView: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var store: Store
    @EnvironmentObject var speech: Speech

    @State private var queue: [String] = []
    @State private var idx = 0
    @State private var revealed = false
    @State private var started = false
    @State private var again: [String] = []
    @State private var doneCount = 0
    @State private var pendingStart = false
    @State private var showQuiz = false
    @State private var showWrongQuiz = false
    @State private var dragW: CGFloat = 0

    private var current: Word? {
        guard idx < queue.count else { return nil }
        return lib.word(queue[idx])
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                if lib.loading {
                    ProgressView()
                } else if !started {
                    startPanel
                } else if idx >= queue.count {
                    donePanel
                } else if let w = current {
                    studyPanel(w)
                } else {
                    donePanel
                }
            }
            .navigationTitle("今日")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showQuiz = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                    .disabled(lib.words.isEmpty)

                    Button {
                        build(force: true)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(store.dueCount + store.settings.dailyNew == 0)
                }
            }
        }
        .sheet(isPresented: $showQuiz) {
            QuizView(pool: quizPool)
                .environmentObject(lib)
                .environmentObject(store)
                .environmentObject(speech)
        }
        .sheet(isPresented: $showWrongQuiz) {
            QuizView(pool: wrongPool)
                .environmentObject(lib)
                .environmentObject(store)
                .environmentObject(speech)
        }
        .onChange(of: lib.loading) { _, isLoading in
            if !isLoading && pendingStart {
                pendingStart = false
                build()
            }
        }
        // 跨过晚 12 点：新一天的到期词自动接上，不用退出重进
        .onChange(of: store.dayStamp) { _, _ in
            guard started, !lib.loading else { return }
            if idx >= queue.count {
                build(force: true)          // 今天的已经学完，直接换成新一天的
            } else {
                let have = Set(queue)
                let more = store.buildQueue(from: lib, reviewLimit: store.settings.reviewLimit)
                    .filter { !have.contains($0) }
                if !more.isEmpty { queue.append(contentsOf: more) }
            }
        }
    }

    /// 测验题库：今日队列 → 已学过的词 → 生词本，不足时补随机
    private var quizPool: [Word] {
        var ids = queue
        if ids.isEmpty { ids = store.learnedIDs() }
        ids.append(contentsOf: Array(store.favs))
        var seen = Set<String>()
        var out: [Word] = []
        for id in ids where !seen.contains(id) {
            seen.insert(id)
            if let w = lib.word(id) { out.append(w) }
        }
        if out.count < 10 {
            for w in lib.words.shuffled() where out.count < 20 {
                if !seen.contains(w.id) {
                    seen.insert(w.id)
                    out.append(w)
                }
            }
        }
        return out
    }

    /// 错词专项题库：错词本里的词，答错多的排前面
    private var wrongPool: [Word] {
        var out: [Word] = []
        for id in store.wrongIDs() {
            if let w = lib.word(id) { out.append(w) }
        }
        return out
    }

    /// 左滑忘记、右滑记得。只在已显示释义时生效，避免误触
    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onChanged { v in
                guard revealed else { return }
                dragW = v.translation.width
            }
            .onEnded { v in
                guard revealed else {
                    dragW = 0
                    return
                }
                let w = v.translation.width
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    dragW = 0
                }
                if abs(w) > 90 {
                    grade(w > 0 ? 4 : 0)
                }
            }
    }

    // MARK: 开始页

    private var startPanel: some View {
        VStack(spacing: 22) {
            if Signing.daysLeft() <= 3 {
                HStack(spacing: 9) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Signing.daysLeft() == 0
                             ? "签名已过期，需要重新安装"
                             : "还有 \(Signing.daysLeft()) 天证书过期")
                            .font(.system(size: 13, weight: .semibold))
                        Text("用 Sideloadly 重新签一次，进度不会丢")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(12)
                .background(Color.orange.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            Spacer()
            Image(systemName: "sun.max.fill")
                .font(.system(size: 54))
                .foregroundStyle(.orange.gradient)
            VStack(spacing: 6) {
                Text("今天要学的")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(store.dueCount + max(0, store.settings.dailyNew - store.todayNewLearned)) 个词")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
            }
            HStack(spacing: 12) {
                StatBox(value: "\(store.dueCount)", title: "待复习", tint: .orange)
                StatBox(value: "\(store.todayCount)", title: "今日已学", tint: .green)
                StatBox(value: "\(store.streak)", title: "连续天", tint: .pink)
            }
            .padding(.horizontal, 24)
            if store.pickCount > 0 || store.favCount > 0 || store.wrongCount > 0 {
                HStack(spacing: 12) {
                    if store.pickCount > 0 {
                        Label("计划 \(store.pickCount)", systemImage: "pin.fill")
                    }
                    if store.favCount > 0 {
                        Label("生词 \(store.favCount)", systemImage: "star.fill")
                    }
                    if store.wrongCount > 0 {
                        Label("错词 \(store.wrongCount)", systemImage: "xmark.circle.fill")
                    }
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 16)
            }
            Spacer()
            if store.wrongCount > 0 {
                Button {
                    showWrongQuiz = true
                } label: {
                    Text("只练错词（\(store.wrongCount)）")
                }
                .buttonStyle(BigButtonStyle(color: .red))
                .padding(.horizontal, 24)
                .padding(.bottom, 10)
            }
            Button {
                build(force: true)
            } label: {
                Text("开始学习")
            }
            .buttonStyle(BigButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    // MARK: 学习页

    private func studyPanel(_ w: Word) -> some View {
        VStack(spacing: 0) {
            // 进度条
            HStack(spacing: 10) {
                ProgressView(value: Double(idx), total: Double(max(queue.count, 1)))
                    .tint(.accentColor)
                Text("\(idx + 1)/\(queue.count)")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    cardHeader(w)
                    if revealed {
                        Divider().padding(.vertical, 14)
                        detail(w)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .offset(x: dragW)
            .simultaneousGesture(swipeGesture)
            .overlay {
                if revealed && abs(dragW) > 40 {
                    Text(dragW > 0 ? "记得" : "忘记")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(dragW > 0 ? Color.green : Color.red)
                        .opacity(Double(min(abs(dragW), 110)) / 110.0)
                        .allowsHitTesting(false)
                }
            }

            bottomBar(w)
        }
    }

    private func cardHeader(_ w: Word) -> some View {
        let c2e = store.settings.cardDirection == "c2e"
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                LevelBadge(level: w.level)
                Chip(text: Topic.name(w.tp))
                Spacer()
                Button {
                    store.toggleFav(w.id)
                    Haptics.tap()
                } label: {
                    Image(systemName: store.isFav(w.id) ? "star.fill" : "star")
                        .font(.system(size: 15))
                        .foregroundStyle(store.isFav(w.id) ? Color.yellow : Color.secondary)
                }
                .buttonStyle(.plain)
                if store.state(w.id).seen > 0 {
                    Text("第 \(store.state(w.id).seen + 1) 次")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
            }

            if c2e && !revealed {
                c2ePrompt(w)
            } else {
                Text(w.w)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .textSelection(.enabled)
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)

                speakRow(w)
            }
        }
    }

    /// 中→英模式：只给中文释义，先让自己回想英文
    private func c2ePrompt(_ w: Word) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let s = w.primary {
                Text(s.z)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 6) {
                Image(systemName: "questionmark.circle")
                Text("回想英文怎么说，再点下面的按钮")
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
        }
    }

    private func speakRow(_ w: Word) -> some View {
        HStack(spacing: 10) {
            Button {
                speech.say(w.w, accent: store.settings.accent)
                Haptics.tap()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "speaker.wave.2.fill")
                    Text(store.settings.accent == "uk" ? "英 /\(w.uk)/" : "美 /\(w.us)/")
                        .font(.system(size: 13))
                }
                .foregroundStyle(.tint)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)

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

    private func detail(_ w: Word) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // 释义
            VStack(alignment: .leading, spacing: 8) {
                ForEach(w.zh) { s in
                    HStack(alignment: .top, spacing: 6) {
                        Text(s.p)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.tint)
                            .frame(width: 34, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(s.z)
                                .font(.system(size: 17))
                            if store.settings.showEN && !s.e.isEmpty {
                                Text(s.e)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            // 用法 · 语法
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("用法 · 语法")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    ForEach(Grammar.tags(for: w), id: \.self) { t in
                        Text(t)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.13), in: Capsule())
                    }
                }

                let fs = Grammar.forms(for: w)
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

                if !w.tip.isEmpty {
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
            }

            // 例句
            if let ex = w.ex.first {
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
                    Text(ex.z)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            // 搭配
            if !w.col.isEmpty {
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

        }
    }

    private func bottomBar(_ w: Word) -> some View {
        VStack(spacing: 10) {
            if !revealed {
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        revealed = true
                    }
                    if store.settings.autoSpeak {
                        speech.say(w.w, accent: store.settings.accent)
                    }
                    Haptics.tap()
                } label: {
                    Text(store.settings.cardDirection == "c2e" ? "显示英文" : "显示释义")
                }
                .buttonStyle(BigButtonStyle())
            } else {
                HStack(spacing: 8) {
                    gradeButton(0, color: .red)
                    gradeButton(3, color: .orange)
                    gradeButton(4, color: .blue)
                    gradeButton(5, color: .green)
                }
                Text("也可以左滑忘记 · 右滑记得")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }

    private func gradeButton(_ g: Int, color: Color) -> some View {
        let (label, icon) = SM2.gradeLabel(g)
        return Button {
            grade(g)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                Text(label)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(color.opacity(0.13),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: 完成页

    private var donePanel: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 58))
                .foregroundStyle(.green.gradient)
            Text("这一轮学完了")
                .font(.system(size: 22, weight: .bold, design: .rounded))
            Text("本次完成 \(doneCount) 个词 · 今天累计 \(store.todayCount) 个")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                StatBox(value: "\(store.streak)", title: "连续学习天数", tint: .pink)
                StatBox(value: "\(store.masteredCount)", title: "已掌握", tint: .green)
            }
            .padding(.horizontal, 24)
            Spacer()
            Button {
                build(force: true)
            } label: {
                Text("再来一轮")
            }
            .buttonStyle(BigButtonStyle(color: .green))
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    // MARK: 逻辑

    private func build(force: Bool = false) {
        lib.loadIfNeeded()
        if force { speech.stop() }
        // 词库还没装载完：先记下意图，等加载完成后由 onChange 重新触发
        if lib.loading || lib.words.isEmpty {
            pendingStart = true
            return
        }
        let q = store.buildQueue(from: lib, reviewLimit: store.settings.reviewLimit)
        queue = q
        idx = 0
        revealed = false
        again = []
        doneCount = 0
        started = true
        if q.isEmpty {
            Haptics.success()
        }
    }

    private func grade(_ g: Int) {
        guard idx < queue.count else { return }
        let id = queue[idx]
        store.record(id, grade: g)
        doneCount += 1
        if g == 0 { again.append(id) }
        speech.stop()

        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
            revealed = false
            if idx + 1 < queue.count {
                idx += 1
            } else if !again.isEmpty {
                queue = again
                again = []
                idx = 0
            } else {
                idx = queue.count
            }
        }
        switch g {
        case 0: Haptics.warn()
        case 5: Haptics.success()
        default: Haptics.tap()
        }
    }
}
