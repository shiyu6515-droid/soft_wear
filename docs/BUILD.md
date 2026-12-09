# 构建说明

## 1. 环境要求

| 项 | 版本 | 说明 |
| --- | --- | --- |
| Flutter | 3.24.x（≥3.22 均可） | `flutter --version` 能看到 Dart 3.4+ |
| JDK | 17 | AGP 8.1 要求；不要用 21（部分 Gradle 版本不兼容） |
| Android SDK | Platform 34 + Build-Tools 34.0.0 | `sdkmanager "platforms;android-34" "build-tools;34.0.0"` |
| Gradle | 8.7（项目已配 `android/gradle/wrapper`） | 首次构建由 wrapper 自动下载 |
| 磁盘 | ≥ 8 GB 空闲 | Gradle 缓存 + Flutter 产物 |

Android 8.0 = API 26，因此 `minSdk = 26`；`targetSdk = 34`。

## 2. 本地构建

```bash
git clone <your-repo> wordcards
cd wordcards

flutter doctor -v          # 确认 Android toolchain 正常、licenses 已接受
flutter pub get            # 拉依赖（不涉及代码生成）

flutter test               # 可选：推荐算法 / 打包 / 导入解析单测
flutter build apk --debug  # 出包
```

产物：

```
build/app/outputs/flutter-apk/app-debug.apk
```

安装：

```bash
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

平板调试建议：

```bash
adb devices                       # 确认设备已连接
adb shell wm size                 # 看当前分辨率
adb shell settings put system accelerometer_rotation 0   # 锁定方向（可选）
adb shell settings put system user_rotation 1            # 0 竖屏 / 1 横屏
```

## 3. 首次构建常见问题

**`flutter.sdk not set in local.properties`**
`android/local.properties` 由 Flutter 自动生成。直接跑 `flutter build apk` 即可；如果手动用 Gradle 构建，先执行一次 `flutter pub get`，或手写：

```properties
flutter.sdk=/absolute/path/to/flutter
sdk.dir=/absolute/path/to/Android/Sdk
```

**`gradlew: No such file or directory`**
仓库里只提交了 `gradle-wrapper.properties`，`gradlew` 与 `gradle-wrapper.jar` 由 Flutter 首次构建时注入。若你的 Flutter 版本没注入，用本机 Gradle 生成：

```bash
cd android && gradle wrapper --gradle-version 8.7 --distribution-type bin && cd ..
```

CI 工作流已经包含这一步。

**`Unsupported class file major version` / Kotlin 编译失败**
JDK 版本不对，切到 17：

```bash
flutter config --jdk-dir /path/to/jdk-17
```

**`Android license status unknown`**

```bash
flutter doctor --android-licenses
```

**Gradle 下载慢**
在 `android/gradle.properties` 里加代理，或把 `distributionUrl` 换成本地/镜像 Gradle 包。

**构建卡在 `Running Gradle task 'assembleDebug'`**
第一次要下载 Gradle + AGP 依赖，10 分钟以上属正常；后续走缓存会快很多。

## 4. GitHub Actions 出包

工作流文件：`.github/workflows/android-debug-apk.yml`

触发方式：

- push 到 `main` / `master`
- 提 PR
- 手动 `workflow_dispatch`

步骤：

1. `analyze-and-test`：`flutter pub get` → `flutter analyze` → `flutter test`
2. `build-debug-apk`：JDK 17 → Gradle 8.7 → Flutter 3.24.5 → 缺 wrapper 时生成 → `flutter build apk --debug`
3. 上传产物 `wordcards-debug-apk`（`app-debug.apk`），并在日志里打印 sha256

下载：仓库 **Actions** → 选一次运行 → 页面底部 **Artifacts** → `wordcards-debug-apk`。

如果 Android 构建失败，`build-logs` 这个 artifact 会带上 Gradle 日志，便于定位。

## 5. 发布相关（第一版不做）

- 不做 release 签名与商店发布；`buildTypes.release` 复用 debug 签名只是为了本地能 `flutter build apk --release` 试跑。
- 需要正式签名时，创建 `android/key.properties` 并在 `android/app/build.gradle` 里换成 `signingConfigs.release`，不要把 keystore 提交进仓库。

## 6. 目录与产物说明

| 路径 | 内容 |
| --- | --- |
| `lib/` | Dart 源码（无生成代码） |
| `test/` | 单元测试（纯 Dart / flutter_test） |
| `android/` | 原生工程，改包名 / minSdk / 应用名在这里 |
| `docs/` | 文档 |
| `build/app/outputs/flutter-apk/` | APK 产物 |
