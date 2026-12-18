#!/usr/bin/env python3
"""同步 GitHub 仓库 About（description / topics）与基础设置。

用法：
    GITHUB_TOKEN=github_pat_xxx GITHUB_REPO=owner/repo python3 scripts/sync_repo_meta.py

内容来自 docs/repo-meta.json。需要 fine-grained token 的
Administration: Read and write（否则 description/topics 可能 403）。
"""
from __future__ import annotations

import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
META = ROOT / "docs" / "repo-meta.json"
API = "https://api.github.com"
TOKEN = os.environ.get("GITHUB_TOKEN", "").strip()
REPO = os.environ.get("GITHUB_REPO", "").strip().strip("/")


def call(method: str, path: str, payload=None):
    body = None if payload is None else json.dumps(payload).encode()
    req = urllib.request.Request(API + path, data=body, method=method)
    req.add_header("Authorization", f"Bearer {TOKEN}")
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("User-Agent", "wordcards-meta")
    if body is not None:
        req.add_header("Content-Type", "application/json")
    last = None
    for _ in range(5):
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = resp.read()
                return resp.status, (json.loads(data) if data else {})
        except urllib.error.HTTPError as e:
            return e.code, {"message": e.read().decode("utf-8", "replace")[:300]}
        except Exception as e:  # 网络抖动重试
            last = e
            time.sleep(2)
    return 0, {"message": str(last)}


def main() -> None:
    if not TOKEN or "/" not in REPO:
        raise SystemExit("需要环境变量 GITHUB_TOKEN 与 GITHUB_REPO=owner/repo")
    meta = json.loads(META.read_text())

    st, repo = call("GET", f"/repos/{REPO}")
    if st != 200:
        raise SystemExit(f"读取仓库失败：{st} {repo.get('message')}")
    print(f"仓库：{repo['full_name']}  private={repo['private']}")
    print(f"当前 description：{repo.get('description')}")

    st, res = call("PATCH", f"/repos/{REPO}", {
        "description": meta["description"],
        "has_issues": True,
        "has_wiki": False,
        "has_projects": False,
        "has_discussions": False,
        "allow_squash_merge": True,
        "allow_merge_commit": False,
        "allow_rebase_merge": False,
        "delete_branch_on_merge": True,
    })
    if st == 200:
        print("✓ description / 基础设置已更新")
    else:
        print(f"✗ 更新 description 失败：{st} {res.get('message')}")
        print("  需要 token 的 Administration: Read and write 权限。")

    st, res = call("PUT", f"/repos/{REPO}/topics", {"names": meta["topics"]})
    if st == 200:
        print("✓ topics 已更新：" + ", ".join(res.get("names", meta["topics"])))
    else:
        print(f"✗ 更新 topics 失败：{st} {res.get('message')}")
        print("  同上，需要 Administration: Read and write。")

    st, repo2 = call("GET", f"/repos/{REPO}")
    if st == 200:
        print(f"复核：private={repo2['private']} description={repo2.get('description')!r}")
        print("topics:", ", ".join(repo2.get("topics") or []))


if __name__ == "__main__":
    main()
