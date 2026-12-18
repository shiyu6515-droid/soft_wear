# 单词卡片 · WordCards

[![Build Debug APK](https://github.com/shiyu6515-droid/soft_wear/actions/workflows/android-debug-apk.yml/badge.svg?branch=main)](https://github.com/shiyu6515-droid/soft_wear/actions/workflows/android-debug-apk.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-1.1.2%2B4-blue)

离线单机背单词 Android 应用。所有数据保存在本机 SQLite，不联网、不要账号，手机和平板通用，横竖屏随意切换。
除英语单词外，也适合专业课术语、缩写和日语词条（长全称、整词换行、四选一、首字提示）。

- 技术栈：**Flutter 3.x + Dart 3**、**SQLite（sqflite）**、**Riverpod**（只用这一套状态管理）、**Material 3**
- 平台：**Android 8.0（API 26）及以上**
- 默认包名：`com.example.wordcards`，默认应用名：`单词卡片`，当前版本 `1.1.2+4`（versionName+versionCode）
- 仓库状态：**public**（开源；2026-12-18 起）
- 更新历史：见 [`CHANGELOG.md`](CHANGELOG.md)

**文档索引**：构建/排错 [`docs/BUILD.md`](docs/BUILD.md) · 发布与版本规范 [`docs/RELEASE.md`](docs/RELEASE.md) · 导入命名规范 [`docs/IMPORT-CONVENTIONS.md`](docs/IMPORT-CONVENTIONS.md) · 维护约定 [`AGENTS.md`](AGENTS.md)

---

## 1. 功能一览

| 模块 | 已实现 |
| --- | --- |
| 数据层级 | 语种 → 词库 → 单元/文件夹 → 单词（单词可「未分类」） |
| 范围选择 | 整个词库 / 单个单元；记忆、测试、推荐、统计、错题本全部跟随当前范围 |
| 语种 | 新增、切换、重命名、删除（二次确认） |
| 词库 | 新建、重命名、删除（二次确认）、手动加词、JSON/CSV 导入、CSV/JSON 导出 |
| 单元 | 新建、重命名、删除；删除时选择「移到未分类 / 移到其他单元 / 连词一起删」；列表显示单词数 |
| 单词 | 词 / 音标 / 词性 / 释义 / 多个可接受答案 / 所属单元；可在单元间移动 |
| 记忆模式 | 3D 翻转卡片、上一个 / 下一个 / 随机下一个 / 认识 / 不认识、进度显示 |
| 测试模式 | 显示词性/分类+释义、输入判定（忽略大小写与首尾空格、支持多答案）、答错进错题本、键盘不遮按钮；可选「首字 + 字数」提示（灯泡开关，持久化） |
| 四选一模式 | 由释义选单词：正确项 + 3 个干扰项，干扰项只来自当前范围；选项顺序按单词 ID 稳定生成（旋转/重建不变），判定与错题本/权重共用同一套逻辑 |
| 术语字段 | 「音标」一栏兼作「英文全称」，「词性」一栏兼作「分类」（设备/协议/网络…）；长音标/全称在词库列表独占一行并省略，卡片正背面自动截断，不再覆盖术语 |
| 错题本 | 错误次数、最近错误时间、用户错误输入、所属词库/单元；按当前单元 / 当前词库 / 全部筛选；单独或整批重测；移出错题本 |
| 推荐算法 | 初期随机不重复；错误越多权重越高，连对降低；连对 3 次降权、连对 5 次暂停主动推荐；错题与最近错误优先；只在当前范围内推荐 |
| 统计 | 当前范围的总词数 / 已学 / 测试正确率 / 错题数，随范围变化 |
| 方案打包 | 一键导出 `.wcard`（ZIP：manifest.json + data.json），含完整学习数据与推荐权重；支持完整方案 / 当前词库 / 当前单元三种范围 |
| 导入还原 | 系统文件选择器选文件 → 校验格式/版本/sha256 → 覆盖还原或合并导入 → 导入前自动备份、失败自动回滚 |
| 交互反馈 | 提示改为屏幕**顶部浮层**（2.4s 自动消失），不再遮挡「认识 / 不认识 / 提交」等底部按钮；颜色带语义：成功=绿，失败与答错=橙红 |
| 判定配色 | 测试判定卡、错题重测结果用固定语义色（正确绿 / 错误橙红），不随主题种子色漂移 |
| 持久化 | 关闭应用、重启设备后词库、进度、错题本、推荐权重、当前范围、当前单词、卡片正反面、测试输入与判定结果都还在 |
| 适配 | 手机单列；平板竖屏上下布局；平板横屏左右分栏；卡片尺寸自适应，文字换行不溢出 |

---

## 2. 界面结构

```
┌──────────────────────────────────────────────┐
│ AppBar：应用名 / 当前范围      错题本 方案 词库 │
├──────────────────────────────────────────────┤
│ 范围条：[语种] [词库] [单元/整个词库]   N 词   │
│ 统计：总词数 · 已学 · 正确率 · 错题            │
│ 模式： [记忆模式] [测试模式]                   │
│                                              │
│              ┌──────────────┐                │
│              │   翻转卡片    │  ← 手机 / 平板竖屏 │
│              └──────────────┘                │
│ 进度 ────────────────────────                │
│ [上一个] [翻转] [下一个] [随机]                │
│ [认识]            [不认识]                    │
└──────────────────────────────────────────────┘
```

平板横屏（宽度 ≥ 600dp 且横屏）时变为左右分栏：左侧固定 300–400dp 控制区（范围选择、统计、模式、入口），右侧居中大卡片或测试区；竖屏回到上下布局。手机始终单列。

---

## 3. 目录结构

```
wordcards/
├── lib/
│   ├── main.dart                  # 入口：锁屏方向、预打开数据库、ProviderScope
│   ├── app.dart                   # MaterialApp / Material 3 主题 / 中文本地化 / 字号限制
│   ├── core/
│   │   ├── app_info.dart          # 应用名、包名、版本、schemaVersion（可改）
│   │   ├── app_theme.dart         # Material 3 亮/暗主题
│   │   ├── responsive.dart        # 手机/平板判定、横屏分栏、卡片尺寸计算
│   │   ├── text_utils.dart        # 答案归一化与判定
│   │   └── ids.dart               # 稳定 ID 生成（合并导入按 ID 去重）
│   ├── data/
│   │   ├── models.dart            # Language / WordBook / UnitFolder / Word / WordStat ...
│   │   └── app_database.dart      # sqflite 建表、CRUD、统计、错题、整库导入导出
│   ├── logic/
│   │   ├── recommender.dart       # 推荐权重与加权抽词
│   │   ├── plan_pack.dart         # .wcard 打包/解析/校验、自动备份
│   │   ├── word_import.dart       # JSON / CSV 单词导入解析
│   │   ├── word_export.dart       # 词库导出 CSV / JSON
│   │   └── file_gateway.dart      # 系统文件选择器 / 另存为 / 分享
│   ├── state/
│   │   ├── app_state.dart         # 不可变 UI 状态
│   │   └── app_controller.dart    # Riverpod Notifier：范围、会话、管理、打包还原
│   └── ui/
│       ├── dialogs.dart           # 二次确认、文本输入、单元删除、导入导出对话框
│       ├── screens/               # home / library / book / word_editor / wrong_book /
│       │                          # wrong_practice / plan
│       └── widgets/               # flip_card / memory_panel / test_panel / pickers / side_panel
├── test/                          # 单元/Widget 测试（60+ 条）
├── samples/                       # 可直接导入的样例词表 / .wcard（英语第3册、日语多邻国、Unit 8…）
├── scripts/
│   ├── bump_version.py            # 升版本 + 写 CHANGELOG（版本号一致性由测试校验）
│   ├── build_apk_via_actions.py   # 推送 + 等 Actions + 取回 APK
│   └── sync_repo_meta.py          # 同步 GitHub 仓库 About（description / topics）
├── android/                       # 原生工程（minSdk 26 / targetSdk 34 / Java 17；固定 debug 签名）
├── .github/
│   ├── workflows/android-debug-apk.yml   # 每次 push 构建 debug APK
│   ├── workflows/release-apk.yml         # 打 tag 自动发 Release + APK
│   ├── ISSUE_TEMPLATE/                   # 缺陷/功能反馈模板
│   └── PULL_REQUEST_TEMPLATE.md
├── docs/
│   ├── BUILD.md                   # 构建与排错详解
│   ├── RELEASE.md                 # 版本、发布、token 权限
│   ├── IMPORT-CONVENTIONS.md      # 词库/单元命名与 CSV 字段约定
│   └── repo-meta.json             # 仓库简介与 topics 的源文件
├── CHANGELOG.md
├── LICENSE                        # MIT
├── AGENTS.md                      # 仓库维护约定
└── pubspec.yaml
```

---

## 4. 数据模型

```
languages(id, name, code, created_at, sort_order)
wordbooks(id, language_id, name, created_at, updated_at)
units(id, wordbook_id, name, sort_order, created_at, updated_at)      -- 单元/文件夹
words(id, language_id, wordbook_id, unit_id NULL=未分类,
      term, phonetic, part_of_speech, meaning, answers(JSON数组),
      created_at, updated_at)
word_stats(word_id PK, wrong_count, correct_streak, correct_count, wrong_total,
           last_wrong_at, last_studied_at, last_known, in_wrong_book, weight)
study_records(id, word_id, known, created_at)                        -- 认识/不认识记录
test_records(id, word_id, wordbook_id, unit_id, correct, input, created_at)
wrong_records(id, word_id, wordbook_id, unit_id, input, created_at)  -- 每次错误明细
app_settings(key, value)                                             -- 当前范围 + 会话快照
```

`word_stats` 里就是需求要求的推荐权重相关状态：错误次数、连续答对次数、最近错误时间、最近学习时间、是否在错题本、当前权重值。

---

## 5. 推荐算法

`lib/logic/recommender.dart`：

```
权重 = 1.0
     + 错误次数 × 0.9
     + 在错题本 ? 1.6 : 0
     − min(连续答对, 4) × 0.45
     + 最近错误时间加成（≤24h +2.0 / ≤72h +1.2 / ≤7天 +0.6）
     → 下限 0.15
连续答对 ≥ 3：移出错题本（提醒「连对达标」）
连续答对 ≥ 5：权重 = 0（暂时不再主动推荐，仍可在卡片里翻到复习）
```

取词：`Recommender.pick(entries, excludeId: 当前单词)` —— 排除当前词避免连续重复；冷启动（全部无学习记录）时等概率随机；否则按权重轮盘抽。权重全为 0（都背熟了）时退化为随机复习。所有候选都来自**当前选择范围**。

---

## 6. `.wcard` 方案文件格式

一个 `.wcard` 就是 ZIP：

```
manifest.json
data.json
```

`manifest.json`：

```json
{
  "format": "wcard",
  "schemaVersion": 1,
  "minAppVersion": "1.0.0",
  "appName": "单词卡片",
  "packageName": "com.example.wordcards",
  "appVersion": "1.0.0",
  "exportedAt": "2026-12-09T20:40:00.000",
  "scope": { "type": "full|wordbook|unit", "languageName": "英语", "wordbookName": "四级词汇", "unitName": "单元 1" },
  "counts": { "words": 120, "word_stats": 118, "wrong_records": 23 },
  "checksum": { "algo": "sha256", "value": "…" }
}
```

`data.json`：`{ "schemaVersion": 1, "exportedAt": "...", "tables": { "languages": [...], "wordbooks": [...], "units": [...], "words": [...], "word_stats": [...], "study_records": [...], "test_records": [...], "wrong_records": [...] } }`

导入校验：`format` 必须为 `wcard`、`schemaVersion` 必须存在且不高于当前应用、`data.json` 的 sha256 必须匹配。也支持单 JSON 方案（同一份 `tables` + `schemaVersion/appVersion/exportedAt`）。

导入方式：

- **覆盖还原**：清空当前所有业务表后写入（会二次确认）；
- **合并导入**：按稳定 ID 去重，冲突项可选「学习状态较新的一条（默认）/ 保留本地 / 使用导入」；
- 导入前自动备份到应用私有目录 `backups/before_import_*.wcard`（保留最近 10 份），
- 整个导入在 SQLite 事务里执行，任何异常都会回滚，原数据不受影响。

导入后 `_reloadFromStoredSelection()` 重新读回语种/词库/单元/当前范围，推荐算法直接基于恢复的 `weight`、`wrong_count`、`correct_streak`、`last_wrong_at` 继续工作。

---

## 7. 平板与横竖屏

- 断点：`shortestSide >= 600` 或 `width >= 720` 判定为平板；其余为手机。
- 平板横屏：`Row(左侧 SidePanel 300–400dp, 右侧内容)`；平板竖屏：`Column(范围+统计, 卡片, 操作)`；手机：单列紧凑布局。
- 卡片尺寸：`min(目标尺寸, 可用空间)`，手机上 `宽-32 / 高 52%`，平板上按分栏可用空间自适应；卡片内容放在 `SingleChildScrollView` 里，长释义自动换行不溢出。极矮屏幕（手机横屏）切换为整体可滚动布局。
- 测试模式：输入框与提交按钮分处「可滚动内容区」和「底部固定条」，配合 `android:windowSoftInputMode="adjustResize"`，键盘弹出时提交按钮始终可见。
- 状态保持：范围、当前单词、卡片正反面、测试输入、判定结果全部在 Riverpod 全局状态里，旋转 / 分屏 / 切后台不会重建容器；同时写进 `app_settings`，冷启动也能恢复到原来那个单词和判定状态。

---

## 8. 构建

完整步骤、环境要求、常见报错见 [`docs/BUILD.md`](docs/BUILD.md)。最短路径：

```bash
# 1) 准备 Flutter 3.24+ / JDK 17 / Android SDK（API 34）
flutter --version

# 2) 拉依赖
flutter pub get

# 3) 跑测试（可选）
flutter test

# 4) 出 debug APK
flutter build apk --debug
# 产物：build/app/outputs/flutter-apk/app-debug.apk
```

或者直接推到 GitHub，让工作流出包：

1. 仓库 → **Actions** → **Build Debug APK** → **Run workflow**；
2. 跑完后在该次 run 页面底部 **Artifacts** 下载 `wordcards-debug-apk`（内含 `app-debug.apk`）。

工作流同时会跑 `flutter analyze` 与 `flutter test`，并用 JDK 17 + Gradle 8.7 + Flutter 3.24.5 构建；缺 `android/gradlew` 时自动用 Gradle 生成 wrapper。

---

## 8.5 样例文件（可直接用来验收导入还原）

| 文件 | 用途 |
| --- | --- |
| `samples/sample-full-plan.wcard` | 完整方案：英语 / 四级词汇 / 单元 1+2，10 个单词，含错题本 4 条与推荐权重。用「方案管理 → 选择文件导入 → 覆盖还原」验证 |
| `samples/sample-full-plan.json` | 同一份数据的单 JSON 方案，验证非 ZIP 格式也能导入 |
| `samples/words-import-sample.csv` | 词库管理 → 导入单词（带表头、含逗号转义、按 unit 列归入单元） |
| `samples/words-import-sample.json` | 同上的 JSON 版本 |

导入 `.wcard` 后应能看到：词库「四级词汇」、两个单元、未分类 2 词，「错题本」里有 4 个待加强单词，且测试时错题明显更容易被抽到（推荐权重已恢复）。

## 9. 配置项

| 想改什么 | 改哪里 |
| --- | --- |
| 应用显示名 | `android/app/src/main/res/values/strings.xml` 的 `app_name` |
| 包名 / applicationId | `android/app/build.gradle` 的 `namespace` 与 `applicationId`；`lib/core/app_info.dart` 的 `packageName` |
| 版本号 | `pubspec.yaml` 的 `version: 1.0.0+1`（`+` 前是 versionName，后是 versionCode） |
| 最低 Android 版本 | `android/app/build.gradle` 的 `minSdk`（默认 26 = Android 8.0） |
| 主题色 | `lib/core/app_theme.dart` 的 `seed` |
| 签名 | `android/app/debug.p12`（固定 debug 密钥，密码 `android`、别名 `androiddebugkey`），改了它以后旧包就不能覆盖安装；仅用于 debug，正式发布请另建 release keystore |
| 示例数据 | `lib/state/app_controller.dart` 的 `_seedIfEmpty()` |
| 推荐权重参数 | `lib/logic/recommender.dart` 的 `computeWeight` |

改包名后记得同步 `MainActivity.kt` 的 `package` 与目录结构（`android/app/src/main/kotlin/<包名路径>/MainActivity.kt`）。

---

## 10. 验收对照

| 验收项 | 实现位置 |
| --- | --- |
| 能编译出 APK / 安装到手机平板 | `flutter build apk --debug`；CI 产物 |
| 2:3 / 3:2 平板横竖屏布局不错乱、不丢状态 | `core/responsive.dart`、`ui/screens/home_screen.dart`、全局 Riverpod 状态 |
| 新增语种 / 词库 / 单元、加词、导入、删除二次确认 | `ui/screens/library_screen.dart`、`book_screen.dart`、`ui/dialogs.dart` |
| 单词归入单元或未分类、可移动 | 单词编辑页所属单元；列表「移动到单元」 |
| 整词库 / 单单元学习测试 | 范围条「整个词库 / 单元」→ `selectUnit` |
| 卡片翻转、认识/不认识 | `ui/widgets/flip_card.dart`、`memory_panel.dart` |
| 测试输入判定、答错进错题本、键盘不遮挡 | `ui/widgets/test_panel.dart` |
| 推荐权重随错误/连对调整且只在范围内 | `logic/recommender.dart` + `word_stats` |
| 统计与错题本按范围过滤 | `scopeStats()`、`listWrongEntries()` |
| 一键打包方案（含错题本 + 权重） | `PlanScreen` → `PlanPacker.build` |
| 一键导入还原（覆盖/合并、失败回滚、导入前备份） | `PlanScreen` → `importPlan` → 事务导入 |
| 重启后数据还在 | SQLite + `app_settings` 会话快照 |
| 离线、文件选择器 | 应用本身不联网（debug 包为热重载保留 INTERNET，release 包无网络权限）；`file_picker` 走 SAF |

---

## 11. 已知边界（第一版）

- 不做账号、云同步、社交、付费、语音识别；不做 release 签名与应用商店发布。
- 方案导入以「整库替换 / 按 ID 合并」为准，不做字段级手工对账 UI。
- 示例数据只在首次启动（数据库为空）时写入，删除后不会自动重建。
- 平板适配以 600dp 断点为准，未针对折叠屏铰链做特殊处理。

## 12. 开发约定

- 状态管理**只用 Riverpod**（`NotifierProvider` + `Provider`），没有混用 Provider/Bloc/GetX。
- 数据库访问集中在 `AppDatabase`，UI 不直接写 SQL。
- 相对导入、无代码生成（没有 build_runner / drift / freezed），`flutter pub get` 后即可编译。

---

## 13. 版本、发布与仓库维护

- **每次更新**：版本号 +1（`versionCode` 必 +1，`versionName` 末位 +1）→ 更新 `CHANGELOG.md` → 推送 `main` → 确认 CI 通过。
- 升版本：`python3 scripts/bump_version.py patch "一句话说明"`（同时改 `pubspec.yaml`、`lib/core/app_info.dart`、README 版本行、`CHANGELOG.md`）。
- 推送 + 出包：`GITHUB_TOKEN=... GITHUB_REPO=shiyu6515-droid/soft_wear python3 scripts/build_apk_via_actions.py`。
- 打 tag（如 `v1.1.1`）会触发 `Release APK` 工作流，自动创建 GitHub Release 并挂上 debug APK。
- 仓库 About（description/topics）由 `docs/repo-meta.json` 维护，`scripts/sync_repo_meta.py` 同步。
- 仓库已公开（public）；不要把 token / release 签名私钥写进仓库。更多细节见 [`docs/RELEASE.md`](docs/RELEASE.md)。

## 14. 许可证

[MIT](LICENSE) © 2026 shiyu6515-droid
