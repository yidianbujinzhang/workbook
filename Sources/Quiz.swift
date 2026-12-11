import SwiftUI
import UIKit
import Foundation

// MARK: - 测验类型

enum QuizKind: String, CaseIterable, Identifiable {
    case spell = "拼写"
    case choice = "选择题"
    case listen = "听音辨词"
    case cloze = "例句填空"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .spell: return "keyboard"
        case .choice: return "list.bullet"
        case .listen: return "ear"
        case .cloze: return "text.append"
        }
    }
}

// MARK: - 测验界面

struct QuizView: View {
    let pool: [Word]

    @EnvironmentObject var store: Store
    @EnvironmentObject var lib: Library
    @EnvironmentObject var speech: Speech
    @Environment(\.dismiss) private var dismiss

    @State private var kind: QuizKind = .spell
    @State private var items: [Word] = []
    @State private var idx = 0
    @State private var text = ""
    @State private var picked: String?
    @State private var judged = false
    @State private var isRight = false
    @State private var options: [String] = []
    @State private var score = 0
    @State private var done = false
    @State private var booted = false

    private var cur: Word? { idx < items.count ? items[idx] : nil }

    private var isChoiceMode: Bool { kind == .choice || kind == .listen }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                if done {
                    resultPanel
                } else if let w = cur {
                    VStack(spacing: 0) {
                        progressBar
                        ScrollView {
                            VStack(alignment: .leading, spacing: 18) {
                                prompt(w)
                                if isChoiceMode {
                                    choiceList(w)
                                } else {
                                    inputArea
                                }
                                if judged {
                                    feedback(w)
                                }
                            }
                            .padding(20)
                        }
                        bottomBar
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 40))
                            .foregroundStyle(.secondary)
                        Text("没有可测验的单词")
                            .foregroundStyle(.secondary)
                        Text("先学几个词，或者把词加入生词本")
                            .font(.footnote)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .navigationTitle("测验")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Picker("模式", selection: $kind) {
                        ForEach(QuizKind.allCases) { k in
                            Text(k.rawValue).tag(k)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
            .onChange(of: kind) { _, _ in
                start()
            }
            .onAppear {
                if !booted {
                    booted = true
                    start()
                }
            }
        }
    }

    // MARK: 流程

    private func start() {
        let src = pool.shuffled()
        items = Array(src.prefix(10))
        idx = 0
        score = 0
        text = ""
        picked = nil
        judged = false
        isRight = false
        done = false
        loadOptions()
    }

    private func loadOptions() {
        guard let w = cur else { options = []; return }
        let all = lib.words
        if kind == .listen {
            var s: [String] = [w.w]
            var tries = 0
            while s.count < 4 && tries < 500 {
                tries += 1
                if let r = all.randomElement(), !s.contains(r.w) {
                    s.append(r.w)
                }
            }
            options = s.shuffled()
        } else {
            let right = w.primary?.z ?? w.w
            var s: [String] = [right]
            var tries = 0
            while s.count < 4 && tries < 500 {
                tries += 1
                if let z = all.randomElement()?.primary?.z, !z.isEmpty, !s.contains(z) {
                    s.append(z)
                }
            }
            options = s.shuffled()
        }
    }

    private func submit() {
        guard !judged, let w = cur else { return }
        if isChoiceMode {
            guard let p = picked else { return }
            let right = kind == .listen ? w.w : (w.primary?.z ?? "")
            isRight = (p == right)
        } else {
            let typed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            isRight = (typed == w.w.lowercased())
        }
        judged = true
        if isRight { score += 1 }
        store.record(w.id, grade: isRight ? 4 : 0)
        if isRight { Haptics.success() } else { Haptics.warn() }
    }

    private func next() {
        if idx + 1 < items.count {
            idx += 1
            text = ""
            picked = nil
            judged = false
            isRight = false
            loadOptions()
        } else {
            done = true
            Haptics.success()
        }
    }

    // MARK: 组件

    private var progressBar: some View {
        HStack(spacing: 10) {
            ProgressView(value: Double(idx), total: Double(max(items.count, 1)))
                .tint(.accentColor)
            Text("\(min(idx + 1, items.count))/\(items.count)")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }

    @ViewBuilder
    private func prompt(_ w: Word) -> some View {
        switch kind {
        case .spell:
            VStack(alignment: .leading, spacing: 10) {
                Text("请拼写这个单词")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                if let s = w.primary {
                    Text(s.z)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(s.p.isEmpty ? "" : "\(s.p) ")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                speakRow(w, showPhonetic: false)
            }
        case .choice:
            VStack(alignment: .leading, spacing: 10) {
                Text("选出正确的中文释义")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(w.w)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
                speakRow(w, showPhonetic: true)
            }
        case .listen:
            VStack(alignment: .leading, spacing: 14) {
                Text("听发音，选出正确的单词")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Button {
                    speech.say(w.w, accent: store.settings.accent)
                    Haptics.tap()
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.system(size: 40))
                        Text("点一下再听一遍")
                            .font(.system(size: 12))
                    }
                    .foregroundStyle(.tint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
                    .background(Color.accentColor.opacity(0.10),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        case .cloze:
            VStack(alignment: .leading, spacing: 10) {
                Text("填入横线处的单词")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                if let m = maskedSentence(w) {
                    Text(m)
                        .font(.system(size: 18, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                    if let z = w.ex.first?.z, !z.isEmpty {
                        Text(z)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("这个词的例句里没有出现原形，直接拼写单词")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    if let s = w.primary {
                        Text(s.z)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func speakRow(_ w: Word, showPhonetic: Bool) -> some View {
        HStack(spacing: 10) {
            Button {
                speech.say(w.w, accent: store.settings.accent)
                Haptics.tap()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "speaker.wave.2.fill")
                    Text("播放发音").font(.system(size: 13))
                }
                .foregroundStyle(.tint)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            if showPhonetic {
                Text("/" + (store.settings.accent == "uk" ? w.uk : w.us) + "/")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var inputArea: some View {
        TextField("输入英文单词", text: $text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(.system(size: 20, weight: .semibold, design: .rounded))
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .disabled(judged)
            .submitLabel(.done)
            .onSubmit {
                if judged { next() } else { submit() }
            }
    }

    @ViewBuilder
    private func choiceList(_ w: Word) -> some View {
        VStack(spacing: 9) {
            ForEach(options, id: \.self) { opt in
                let selected = (picked == opt)
                let right = isAnswer(opt, w)
                Button {
                    guard !judged else { return }
                    picked = opt
                    submit()
                } label: {
                    HStack(spacing: 10) {
                        Text(opt)
                            .font(.system(size: kind == .listen ? 18 : 15,
                                          weight: kind == .listen ? .semibold : .regular,
                                          design: kind == .listen ? .rounded : .default))
                            .multilineTextAlignment(.leading)
                        Spacer()
                        if judged && right {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else if judged && selected && !right {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.red)
                        }
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(fillColor(opt, w, selected: selected, right: right),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func isAnswer(_ opt: String, _ w: Word) -> Bool {
        kind == .listen ? opt == w.w : opt == (w.primary?.z ?? "")
    }

    private func fillColor(_ opt: String, _ w: Word, selected: Bool, right: Bool) -> Color {
        if judged {
            if right { return Color.green.opacity(0.18) }
            if selected { return Color.red.opacity(0.16) }
        }
        return selected ? Color.accentColor.opacity(0.14) : Color(.secondarySystemGroupedBackground)
    }

    @ViewBuilder
    private func feedback(_ w: Word) -> some View {
        if isRight {
            HStack(spacing: 7) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                Text("答对了")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.green)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: "xmark.seal.fill")
                        .foregroundStyle(.red)
                    Text("拼写不对")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.red)
                }
                Text("正确写法：\(w.w)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                if !isChoiceMode, !text.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text("你写的是：\(text)")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                if let s = w.primary {
                    Text(s.z)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Text("这个词已排进明天的复习")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            if judged {
                Button {
                    next()
                } label: {
                    Text(idx + 1 < items.count ? "下一题" : "看结果")
                }
                .buttonStyle(BigButtonStyle(color: isRight ? .green : .orange))
            } else if !isChoiceMode {
                Button {
                    submit()
                } label: {
                    Text("提交")
                }
                .buttonStyle(BigButtonStyle())
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            } else {
                Text("点选一个选项")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 18)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }

    private var resultPanel: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: score == items.count ? "star.circle.fill" : "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.green.gradient)
            Text("\(score) / \(items.count)")
                .font(.system(size: 36, weight: .bold, design: .rounded))
            Text(score == items.count ? "全对，这批词稳了" : "答错的已排进明天复习")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                start()
            } label: {
                Text("再来一轮")
            }
            .buttonStyle(BigButtonStyle())
            .padding(.horizontal, 24)

            Button {
                dismiss()
            } label: {
                Text("完成")
            }
            .buttonStyle(BigButtonStyle(color: .gray))
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }

    // MARK: 例句挖空

    private func maskedSentence(_ w: Word) -> String? {
        guard let ex = w.ex.first else { return nil }
        var s = ex.e
        var cands = Set<String>()
        cands.insert(w.w)
        for f in Grammar.forms(for: w) {
            var v = f.value
            v = v.replacingOccurrences(of: "more ", with: "")
            v = v.replacingOccurrences(of: "most ", with: "")
            if !v.contains(" ") { cands.insert(v) }
        }
        var replaced = false
        for c in cands.sorted(by: { $0.count > $1.count }) {
            if c.isEmpty || c.count < 2 { continue }
            let pattern = "\\b" + NSRegularExpression.escapedPattern(for: c) + "\\b"
            guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let range = NSRange(s.startIndex..<s.endIndex, in: s)
            if re.firstMatch(in: s, options: [], range: range) != nil {
                s = re.stringByReplacingMatches(in: s, options: [], range: range, withTemplate: "_____")
                replaced = true
            }
        }
        return replaced ? s : nil
    }
}
