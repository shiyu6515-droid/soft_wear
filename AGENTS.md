# 仓库约定（给后续维护者 / 自动化 Agent）

- **仓库为 public**（所有者 2026-12-18 决定公开）；提交前确认没有带 token、release 签名私钥等敏感信息。
- **每次修改都要**：版本号 +1 → 更新 `CHANGELOG.md` → 提交 → 推送 GitHub `main` → 确认 **Build Debug APK** 工作流通过。
  - 快捷做法：`python3 scripts/bump_version.py patch "一句话说明"`，再 `GITHUB_TOKEN=... GITHUB_REPO=shiyu6515-droid/soft_wear python3 scripts/build_apk_via_actions.py`
  - 详细步骤与 token 权限见 `docs/RELEASE.md`。
- 版本规则：`versionName` 末位 +1（如 1.1.0 → 1.1.1），新功能可升中间位；`versionCode` 每次必 +1；改版本时 `pubspec.yaml` 与 `lib/core/app_info.dart` 必须一致（有测试校验）。
- 改了用户可见行为就同步更新 `README.md` / `docs/`；改了仓库定位就更新 GitHub 仓库 About（见 `scripts/sync_repo_meta.py`）。
- 提交信息用中文 + conventional 前缀：`feat:` / `fix:` / `docs:` / `test:` / `ci:` / `chore:`。
- 不提交 release 签名私钥；`android/app/debug.p12` 只是固定的 debug 签名，用于覆盖安装。
- 导入规范（词库 `第N册`、单元 `Unit M`）见 `docs/IMPORT-CONVENTIONS.md`。
