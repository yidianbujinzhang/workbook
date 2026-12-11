# 单词本 · 自用版

一个完全免费、无内购、无广告的 iPhone 背单词 App，用 SwiftUI 原生写。

- **7298 词**，CEFR A1–C2 全覆盖
- 每词：英/美双音标、多条中英释义、2 条双语例句、常用搭配、词族、近义词、易混辨析
- **SM-2 间隔复习**：忘记 / 模糊 / 记得 / 熟练 四档评价，自动排下次复习时间
- **系统 TTS 发音**，离线可用，美式/英式可切换，单词和例句都能读
- 数据全部存本地，无需注册登录

---

## 装机步骤

看 [安装指南.md](安装指南.md)，从"传到 GitHub"开始照着做。

一句话流程：
**代码传到 GitHub → Actions 自动编译出 ipa → Windows 用 Sideloadly 签名装进 iPhone → 每 7 天重签一次**

---

## 目录结构

```
Sources/
  App.swift          入口、TabView、通用组件（等级徽章/统计块/加载页）
  Models.swift       Word / Sense / Level / CardState，SM-2 算法
  Store.swift        词库加载、学习记录持久化、每日队列计算
  Speech.swift       系统 TTS、触感反馈
  TodayView.swift    今日学习：卡片、释义展开、四档评价、完成页
  AtlasView.swift    词库浏览、搜索、等级筛选、词条详情
  MeView.swift       统计、14 天热力图、设置、清空数据
Resources/
  words.json         全部词条（6.1 MB）
  Info.plist         应用信息
  Assets.xcassets    App 图标
project.yml          XcodeGen 工程描述（关键：无签名配置）
.github/workflows/   GitHub Actions 云编译流水线
```

---

## 词库格式

`Resources/words.json` 是一个数组，每个元素：

```json
{
  "id": "library",
  "w": "library",
  "uk": "/ˈlaɪbrəri/",
  "us": "/ˈlaɪbreri/",
  "zh": [{"p": "n.", "z": "图书馆；藏书室", "e": "A place where people read or borrow books."}],
  "ex": [{"e": "I borrowed three books from the library.", "z": "我从图书馆借了三本书。"}],
  "col": ["public library｜公共图书馆"],
  "fam": ["librarian (n.)"],
  "tip": "library 是借阅的图书馆，bookshop 是书店。",
  "lv": "A1",
  "tp": "education",
  "syn": []
}
```

字段说明：

| 字段 | 含义 |
|---|---|
| id | 唯一标识，学习记录按这个存 |
| w | 单词 |
| uk / us | 英式 / 美式音标 |
| zh | 释义数组：词性 p、中文 z、英文 e |
| ex | 例句数组：英文 e、中文 z |
| col | 常用搭配，用全角竖线 ｜ 分隔 |
| fam | 词族 |
| tip | 易混辨析提示 |
| lv | CEFR 等级 A1–C2 |
| tp | 话题 key |
| syn | 近义词（可选） |

换成自己的词表也能跑，保持这个结构即可。

---

## 技术细节

- **最低系统**：iOS 17.0（代码里用了 iOS 17 的 `onChange` 双参数签名）
- **依赖**：零第三方库，只有系统框架 SwiftUI / AVFoundation / UIKit
- **编译**：GitHub Actions `macos-latest` + XcodeGen 生成工程 + `xcodebuild` 无签名构建
- **体积**：约 8 MB（6.1 MB 全是词库）
- **复习算法**：SM-2，评价 0/3/4/5 映射到 忘记/模糊/记得/熟练，初始 EF 2.5，下限 1.3，间隔 1 → 6 → 上次×EF

---

## 授权

- 代码：本仓库自用，无限制
- 词库数据：来自 [designfuchen/word-atlas](https://github.com/designfuchen/word-atlas)，词条文本、例句、插画与录音按 **CC BY 4.0** 授权，署名 Word Atlas contributors（词光）
- 本项目未包含原项目的插画和音频资源，发音改用系统 TTS

如果你要公开发布或商用，请遵守 CC BY 4.0 的署名要求。

---

## 版本号规则（每次发版必须同步）

三段式 `x.y.z`，按改动量决定动哪一位：

| 改动性质 | 动哪一位 | 示例 |
|---|---|---|
| 小改动（修 bug、调数值、补文案） | 第三位 +1 | 1.1.0 → 1.1.1 |
| 中等改动（加功能、改交互） | 第二位 +1，第三位归零 | 1.1.3 → 1.2.0 |
| 大改动（重做架构、换形态） | 第一位 +1，后两位归零 | 1.4.2 → 2.0.0 |

**不要手改，一律用脚本**，它会同时改三处，避免只改一处导致界面显示的还是旧号：

```bash
python scripts/bump_version.py patch   # 小改动
python scripts/bump_version.py minor   # 中等改动
python scripts/bump_version.py major   # 大改动
python scripts/bump_version.py show    # 看当前版本
python scripts/bump_version.py set 2.3.1
```

脚本同步的三处：

1. `Resources/Info.plist` 的 `CFBundleShortVersionString`
2. `Resources/Info.plist` 的 `CFBundleVersion`（每次发版 +1）
3. `Sources/Version.swift` 的兜底常量

App 内「我的 → 关于 → 版本」通过 `AppVersion.display` 读 Bundle，只显示版本号本身（如 `1.1.0`），不带括号和构建号，也不再写死。
