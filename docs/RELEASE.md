# 发布与版本规范

## 规则

1. **每次修改都要推送**：改完代码/文档 → 升版本 → 更新 CHANGELOG → `git push` 到 `main` → 确认 Actions「Build Debug APK」通过。
2. **版本号 +1**：`versionCode`（`+` 后面的数字）每次必 +1；`versionName` 末位 +1（新功能可升中间位）。
3. `pubspec.yaml` 的 `version: x.y.z+N` 与 `lib/core/app_info.dart` 的 `version` / `buildNumber` 必须同步（`test/app_version_test.dart` 会校验）。
4. 仓库为 **public**（2026-12-18 起公开）；不提交 release 签名密钥与 token。

## 一次发布的命令

```bash
# 1) 升版本 + 写 CHANGELOG（自动改 pubspec / AppInfo / README 版本行）
python3 scripts/bump_version.py patch "修复：xxx"

# 2) 提交
git add -A
git commit -m "chore(release): v1.1.1"

# 3) 推送 + 触发 CI + 拉回 arm64 APK（脚本内部会 push 并轮询 Actions）
GITHUB_TOKEN=github_pat_xxx GITHUB_REPO=shiyu6515-droid/soft_wear PREFER_ARM64=1 \
  python3 scripts/build_apk_via_actions.py

# 4) 同步 GitHub 仓库 About（description / topics）
GITHUB_TOKEN=github_pat_xxx GITHUB_REPO=shiyu6515-droid/soft_wear \
  python3 scripts/sync_repo_meta.py
```

可选：打 tag 触发 `Release APK` 工作流（自动创建 GitHub Release 并把 debug APK 挂上去）：

```bash
git tag v1.1.1 && git push origin v1.1.1
```

## Token 权限（fine-grained）

| 权限 | 用途 |
| --- | --- |
| Contents: Read and write | 推代码、打 tag、创建 Release |
| Actions: Read and write | 触发 / 读取工作流 |
| Workflows: Read and write | 推送 `.github/workflows/` 下的文件 |
| Administration: Read and write | 改仓库 About（description / topics），可选 |

过期时间按需设置；用完可撤销，撤销不影响 CI 的 `GITHUB_TOKEN`。

## 产物

- Actions artifact：`wordcards-debug-apk`（universal）、`wordcards-apk-arm64`、`wordcards-apk-armv7`。
- 本地下载：`/sdcard/Download/DSH-Go/`（脚本 `DEST` 可改）。
