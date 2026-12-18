#!/usr/bin/env python3
"""把 wordcards 推到 GitHub、触发 Build Debug APK、把产物拉回本机。

用法：
    GITHUB_TOKEN=github_pat_xxx GITHUB_REPO=owner/repo python3 scripts/build_apk_via_actions.py
可选：
    BRANCH=main            默认 main
    WORKFLOW=android-debug-apk.yml
    DEST=/sdcard/Download/DSH-Go
    TIMEOUT=1800           最长等待秒数
    SKIP_PUSH=1            只等构建 + 取包（仓库已推好时用）

只用标准库，不依赖 gh CLI。
"""
from __future__ import annotations

import io
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
import zipfile

API = "https://api.github.com"
TOKEN = os.environ.get("GITHUB_TOKEN", "").strip()
REPO = os.environ.get("GITHUB_REPO", "").strip().strip("/")
BRANCH = os.environ.get("BRANCH", "main")
WORKFLOW = os.environ.get("WORKFLOW", "android-debug-apk.yml")
DEST = os.environ.get("DEST", "/sdcard/Download/DSH-Go")
TIMEOUT = int(os.environ.get("TIMEOUT", "1800"))
SKIP_PUSH = os.environ.get("SKIP_PUSH") == "1"
UA = "wordcards-build-helper"


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


_OPENER = urllib.request.build_opener(_NoRedirect)


def die(msg: str, code: int = 1):
    print(f"✗ {msg}", flush=True)
    sys.exit(code)


def api(path: str, method: str = "GET", data: dict | None = None, raw: bool = False, tries: int = 8):
    """带重试的 REST 调用（手机网络/VPN 下偶发 SSL 中断）。"""
    last = None
    for attempt in range(tries):
        try:
            return _api_once(path, method, data, raw)
        except urllib.error.HTTPError:
            raise
        except Exception as e:  # URLError / ssl 错误 / 超时
            last = e
            time.sleep(min(15, 2 + attempt * 3))
    raise last if last else RuntimeError("api failed")


def _api_once(path: str, method: str, data: dict | None, raw: bool):
    url = path if path.startswith("https://") else f"{API}{path}"
    body = None if data is None else json.dumps(data).encode()
    req = urllib.request.Request(url, data=body, method=method)
    req.add_header("Authorization", f"Bearer {TOKEN}")
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("X-GitHub-Api-Version", "2022-11-28")
    req.add_header("User-Agent", UA)
    if body is not None:
        req.add_header("Content-Type", "application/json")
    with urllib.request.urlopen(req, timeout=60) as resp:
        payload = resp.read()
        if raw:
            return payload
        return json.loads(payload or b"{}")


def download(url: str, tries: int = 6) -> bytes:
    """下载 artifact：签名 URL 不需要（也不该带）Authorization。"""
    last = None
    for attempt in range(tries):
        try:
            return _download_once(url)
        except urllib.error.HTTPError:
            raise
        except Exception as e:
            last = e
            time.sleep(3 + attempt * 3)
    raise last if last else RuntimeError("download failed")


def _download_once(url: str, auth: bool = True, depth: int = 0) -> bytes:
    """手动处理 302：Azure 签名 URL 带上 Authorization 会 401，跳转后必须去掉。"""
    req = urllib.request.Request(url)
    req.add_header("User-Agent", UA)
    if auth and url.startswith(API):
        req.add_header("Authorization", f"Bearer {TOKEN}")
        req.add_header("Accept", "application/vnd.github+json")
    try:
        with _OPENER.open(req, timeout=300) as resp:
            return resp.read()
    except urllib.error.HTTPError as e:
        if e.code in (301, 302, 303, 307, 308) and depth < 5:
            return _download_once(e.headers["Location"], auth=False, depth=depth + 1)
        raise


def run(cmd: list[str], check: bool = True, **kw):
    print("$", " ".join(c if "TOKEN" not in c else "<redacted>" for c in cmd), flush=True)
    return subprocess.run(cmd, check=check, **kw)


def main():
    if not TOKEN:
        die("缺少 GITHUB_TOKEN")
    if not REPO or REPO.count("/") != 1:
        die("缺少 GITHUB_REPO=owner/repo")

    me = api("/user")
    print(f"✓ token 属于 @{me['login']}", flush=True)

    # 1) 仓库是否存在（不存在就尝试创建私有仓库）
    try:
        repo_info = api(f"/repos/{REPO}")
        print(f"✓ 仓库存在：{repo_info['full_name']}（private={repo_info['private']}）", flush=True)
    except urllib.error.HTTPError as e:
        if e.code != 404:
            die(f"读取仓库失败：HTTP {e.code} {e.read()[:200]!r}")
        owner, name = REPO.split("/")
        if owner.lower() != me["login"].lower():
            die(f"仓库 {REPO} 不存在；非本人账号的仓库需要你先手动创建空仓库")
        print("… 仓库不存在，尝试创建私有仓库", flush=True)
        try:
            api("/user/repos", "POST", {"name": name, "private": True, "auto_init": False})
            print(f"✓ 已创建私有仓库 {REPO}", flush=True)
        except urllib.error.HTTPError as e2:
            die(f"创建仓库失败（token 需要 Administration 写权限，或你手动建空仓库）：HTTP {e2.code}")

    head = subprocess.run(["git", "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    if not head:
        die("当前目录不是 git 仓库")

    # 2) 推送（token 只出现在一次性 URL 里，不写进 remote 配置）
    if not SKIP_PUSH:
        auth_url = f"https://x-access-token:{TOKEN}@github.com/{REPO}.git"
        run(["git", "remote", "remove", "origin"], check=False, capture_output=True)
        run(["git", "remote", "add", "origin", f"https://github.com/{REPO}.git"])
        for attempt in range(5):
            try:
                run(["git", "push", "--force", auth_url, f"HEAD:refs/heads/{BRANCH}"])
                break
            except subprocess.CalledProcessError as e:
                if attempt == 4:
                    die(f"git push 连续失败（VPN/TLS 不稳）：exit {e.returncode}")
                print(f"… push 失败，{5 + attempt * 5}s 后重试", flush=True)
                time.sleep(5 + attempt * 5)

    # 3) 等工作流跑完
    print("… 等待 Actions 启动", flush=True)
    deadline = time.time() + TIMEOUT
    run_id = None
    while time.time() < deadline:
        try:
            # 直接按工作流查询，避免最近 10 条被 Dependabot / PR 的运行挤出
            runs = api(
                f"/repos/{REPO}/actions/workflows/{WORKFLOW}/runs?per_page=30"
            )["workflow_runs"]
        except urllib.error.HTTPError as e:
            if e.code in (401, 403):
                die(f"读取 Actions 失败：HTTP {e.code}（token 需要 Actions 权限）")
            print(f"… 网络抖动（HTTP {e.code}），继续重试", flush=True)
            time.sleep(10)
            continue
        except Exception as e:
            print(f"… 网络抖动（{type(e).__name__}），继续重试", flush=True)
            time.sleep(10)
            continue
        # 只认这次提交对应的「Build Debug APK」run：
        # Dependabot 等其它工作流的 head_sha 也会指向同一提交，不能混进来
        candidates = [r for r in runs if r["head_sha"] == head]
        if not candidates:
            print(f"… 还没看到 {head[:7]} 的 run，继续等", flush=True)
            time.sleep(15)
            continue
        if candidates:
            run_id = candidates[0]["id"]
            status, concl = candidates[0]["status"], candidates[0]["conclusion"]
            print(f"… run {run_id}: {status} {concl or ''}", flush=True)
            if status == "completed":
                if concl != "success":
                    die(f"构建失败（{concl}），打开 https://github.com/{REPO}/actions/runs/{run_id} 看日志")
                break
        time.sleep(15)
    if run_id is None:
        die("超时：没有看到工作流启动，检查 .github/workflows/android-debug-apk.yml 是否在分支上")

    # 4) 取 artifact
    try:
        arts = api(f"/repos/{REPO}/actions/runs/{run_id}/artifacts")["artifacts"]
    except Exception as e:
        die(f"读取产物列表失败（{type(e).__name__}: {e}），可直接打开 https://github.com/{REPO}/actions/runs/{run_id} 手动下载")
    prefer = os.environ.get("ARTIFACT") or ("wordcards-apk-arm64" if os.environ.get("PREFER_ARM64") == "1" else "wordcards-debug-apk")
    target = next((a for a in arts if a["name"] == prefer), None)
    if target is None:
        target = next((a for a in arts if a["name"] == "wordcards-debug-apk"), None)
    if target is None:
        die(f"没有找到 wordcards-debug-apk 产物，实际有：{[a['name'] for a in arts]}")
    print(f"… 下载 artifact（{target['size_in_bytes'] // 1024} KB）", flush=True)
    blob = download(target["archive_download_url"])

    apk_name = "app-debug.apk"
    with zipfile.ZipFile(io.BytesIO(blob)) as z:
        member = next((n for n in z.namelist() if n.endswith(".apk")), None)
        if member is None:
            die(f"压缩包里没有 apk：{z.namelist()}")
        data = z.read(member)
        apk_name = os.path.basename(member)

    os.makedirs(DEST, exist_ok=True)
    out = os.path.join(DEST, apk_name)
    with open(out, "wb") as f:
        f.write(data)
    local_copy = os.path.join(os.getcwd(), "build", apk_name)
    os.makedirs(os.path.dirname(local_copy), exist_ok=True)
    shutil.copyfile(out, local_copy)

    import hashlib

    print(f"✓ APK: {out}")
    print(f"  大小: {len(data) / 1024 / 1024:.1f} MB")
    print(f"  sha256: {hashlib.sha256(data).hexdigest()}")
    print(f"  副本: {local_copy}")


if __name__ == "__main__":
    main()
