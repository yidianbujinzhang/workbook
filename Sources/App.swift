import SwiftUI

// MARK: - 通用样式

struct LevelBadge: View {
    let level: Level
    var body: some View {
        Text(level.label)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(LevelColor.of(level), in: Capsule())
    }
}

enum LevelColor {
    static func of(_ l: Level) -> Color {
        switch l {
        case .a1: return Color(red: 0.30, green: 0.75, blue: 0.55)
        case .a2: return Color(red: 0.25, green: 0.68, blue: 0.78)
        case .b1: return Color(red: 0.30, green: 0.52, blue: 0.90)
        case .b2: return Color(red: 0.55, green: 0.42, blue: 0.88)
        case .c1: return Color(red: 0.82, green: 0.45, blue: 0.75)
        case .c2: return Color(red: 0.90, green: 0.45, blue: 0.40)
        }
    }
}

struct Chip: View {
    let text: String
    var color: Color = Color(.tertiarySystemFill)
    var fg: Color = .secondary

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }
}

struct StatBox: View {
    let value: String
    let title: String
    var tint: Color = .accentColor

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct BigButtonStyle: ButtonStyle {
    var color: Color = .accentColor
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(color.opacity(configuration.isPressed ? 0.75 : 1),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

// MARK: - 加载页

struct LoadingView: View {
    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "text.book.closed.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.tint)
                Text("单词本")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                ProgressView()
                    .controlSize(.large)
                Text("正在装载 7298 个词条…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - 入口

@main
struct WordBookApp: App {
    @StateObject private var lib = Library()
    @StateObject private var store = Store()
    @StateObject private var speech = Speech()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(lib)
                .environmentObject(store)
                .environmentObject(speech)
                .preferredColorScheme(nil)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var lib: Library
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @State private var tab = 0

    /// 每分钟自检一次：App 挂在后台/前台跨过晚 12 点也能自动换天
    private let dayTick = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            TabView(selection: $tab) {
                TodayView()
                    .tabItem { Label("今日", systemImage: "sun.max.fill") }
                    .tag(0)
                AtlasView()
                    .tabItem { Label("词库", systemImage: "books.vertical.fill") }
                    .tag(1)
                FreeView()
                    .tabItem { Label("自由", systemImage: "book.fill") }
                    .tag(2)
                WritingView()
                    .tabItem { Label("写作", systemImage: "square.and.pencil") }
                    .tag(3)
                MeView()
                    .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                    .tag(4)
            }

            if lib.loading {
                LoadingView()
                    .transition(.opacity)
            }
        }
        .onAppear {
            lib.loadIfNeeded()
            store.refreshDayIfNeeded()
        }
        .onChange(of: phase) { _, _ in store.refreshDayIfNeeded() }
        .onReceive(dayTick) { _ in store.refreshDayIfNeeded() }
    }
}
