#!/usr/bin/env python3
"""升版本号：改 pubspec.yaml、lib/core/app_info.dart、README 版本行，并写 CHANGELOG。

用法：
    python3 scripts/bump_version.py patch "修复：xxx"
    python3 scripts/bump_version.py minor "新增：xxx"
    python3 scripts/bump_version.py major "不兼容：xxx"
    python3 scripts/bump_version.py patch --no-changelog "只升版本"

规则：versionName 按 major/minor/patch 语义递增；versionCode（+ 后面）每次必 +1。
"""
from __future__ import annotations

import datetime
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PUBSPEC = ROOT / "pubspec.yaml"
APP_INFO = ROOT / "lib" / "core" / "app_info.dart"
README = ROOT / "README.md"
CHANGELOG = ROOT / "CHANGELOG.md"


def bump(part: str, version: str) -> str:
    major, minor, patch = (int(x) for x in version.split("."))
    if part == "major":
        major, minor, patch = major + 1, 0, 0
    elif part == "minor":
        minor, patch = minor + 1, 0
    elif part == "patch":
        patch += 1
    else:
        raise SystemExit(f"未知 part：{part}（可选 major/minor/patch）")
    return f"{major}.{minor}.{patch}"


def main() -> None:
    if len(sys.argv) < 2 or sys.argv[1] not in {"major", "minor", "patch"}:
        raise SystemExit(__doc__)
    part = sys.argv[1]
    rest = sys.argv[2:]
    no_changelog = "--no-changelog" in rest
    notes = [a for a in rest if not a.startswith("--")]
    note = notes[0] if notes else "常规更新"

    pubspec = PUBSPEC.read_text()
    m = re.search(r"^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$", pubspec, re.M)
    if not m:
        raise SystemExit("pubspec.yaml 找不到 version: x.y.z+N")
    old_name = f"{m.group(1)}.{m.group(2)}.{m.group(3)}"
    old_build = int(m.group(4))
    new_name = bump(part, old_name)
    new_build = old_build + 1
    pubspec = pubspec[: m.start()] + f"version: {new_name}+{new_build}" + pubspec[m.end():]
    PUBSPEC.write_text(pubspec)

    app_info = APP_INFO.read_text()
    app_info = re.sub(r"static const String version = '[^']*';",
                      f"static const String version = '{new_name}';", app_info)
    app_info = re.sub(r"static const int buildNumber = \d+;",
                      f"static const int buildNumber = {new_build};", app_info)
    APP_INFO.write_text(app_info)

    if README.exists():
        readme = README.read_text()
        readme = re.sub(r"版本 `\d+\.\d+\.\d+\+\d+`", f"版本 `{new_name}+{new_build}`", readme)
        readme = re.sub(r"version-\d+\.\d+\.\d+%2B\d+-blue", f"version-{new_name}%2B{new_build}-blue", readme)
        README.write_text(readme)

    if not no_changelog and CHANGELOG.exists():
        changelog = CHANGELOG.read_text()
        today = datetime.date.today().isoformat()
        section = f"## [{new_name}] - {today}\n\n- {note}\n\n"
        if "## [" in changelog:
            idx = changelog.index("## [")
            changelog = changelog[:idx] + section + changelog[idx:]
        else:
            changelog = changelog.rstrip() + "\n\n" + section

        # 已存在同名块（重复执行）时不重复插入
        if changelog.count(f"## [{new_name}]") > 1:
            first = changelog.index(f"## [{new_name}]")
            second = changelog.index(f"## [{new_name}]", first + 1)
            changelog = changelog[:second] + changelog[second:].replace(section, "", 1)
        CHANGELOG.write_text(changelog)

    print(f"{old_name}+{old_build} -> {new_name}+{new_build}")
    print("下一步：git add -A && git commit -m \"chore(release): v" + new_name + "\"")
    print("然后：GITHUB_TOKEN=... GITHUB_REPO=owner/repo python3 scripts/build_apk_via_actions.py")


if __name__ == "__main__":
    main()
