#!/usr/bin/env bash
# Forge 依赖供给（运维在门禁主机上执行；门禁本身不联网）。
#
#   ./provision_deps.sh            按 foundry.lock 安装 lib/*（需联网：git clone --depth 1 --branch <tag>），
#                                  逐个核对 commit = lock.rev 与内容树摘要 = deps.sha256，任一不符即删临时目录并失败。
#                                  已安装且摘要相符的依赖跳过；摘要不符的旧目录被替换（不迁就本地改动）。
#   ./provision_deps.sh --verify   只核对已安装的 lib/*（离线；门禁 G-ETH-BRIDGE-PRAGUE-SUITE 调用）。
#                                  缺失 / 摘要不符 ⇒ 退出 1，并打印 `ENV:` 提示。
#
# 钉值单一来源：foundry.lock（tag + commit）与 deps.sha256（`<tree-sha256>  lib/<name>  <git url>`）。
# 内容树摘要 = sha256( 按路径排序的每个文件 `路径 \0 sha256(内容) \n` )，路径相对依赖根；跳过 .git 与依赖自身的
# lib/（依赖的子模块不属于被钉仓库本身，本仓 remappings 也不引用它们）。符号链接按链接目标字符串计。
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
MODE=install
[[ "${1:-}" == "--verify" ]] && MODE=verify

python3 -I - "$MODE" <<'PY'
import hashlib, json, os, re, shutil, subprocess, sys, tempfile

mode = sys.argv[1]
lock = json.load(open("foundry.lock", encoding="utf-8"))
pins = {}
for line in open("deps.sha256", encoding="utf-8"):
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    f = line.split()
    if len(f) != 3:
        sys.exit(f"deps.sha256 行须恰 3 列（摘要 路径 URL）：{line!r}")
    digest, path, url = f
    if not re.fullmatch(r"[0-9a-f]{64}", digest):
        sys.exit(f"deps.sha256 摘要非 64 位小写十六进制：{digest!r}")
    if not url.startswith("https://github.com/") or not re.fullmatch(r"https://github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+", url):
        sys.exit(f"deps.sha256 URL 须为 https://github.com/<org>/<repo>：{url!r}")
    pins[path] = (digest, url)
if set(pins) != set(lock):
    sys.exit(f"deps.sha256 与 foundry.lock 依赖集不一致：{sorted(set(pins) ^ set(lock))}")
for path, ent in lock.items():
    if not re.fullmatch(r"lib/[A-Za-z0-9._-]+", path) or path.split("/")[1] in (".", ".."):
        sys.exit(f"foundry.lock 路径须为 lib/<name>：{path!r}")
    tag = ent.get("tag", {})
    if not re.fullmatch(r"[0-9a-f]{40}", tag.get("rev", "")):
        sys.exit(f"{path}: foundry.lock rev 须为 40 位小写十六进制 commit：{tag.get('rev')!r}")
    if not re.fullmatch(r"[A-Za-z0-9._/-]+", tag.get("name", "")) or tag["name"].startswith("-"):
        sys.exit(f"{path}: foundry.lock tag 名非法：{tag.get('name')!r}")

def nested_lib_files(root):
    """依赖自带 lib/（子模块位）下的文件：被钉仓库不含它们，出现即视为未按 lock 供给（会改写 forge 自动映射）。"""
    out = []
    for dp, _dns, fns in os.walk(os.path.join(root, "lib")):
        out += [os.path.relpath(os.path.join(dp, f), root) for f in fns]
    return out

def tree_digest(root):
    rows = []
    for dp, dns, fns in os.walk(root):
        rel_dp = os.path.relpath(dp, root)
        # 符号链接目录不展开（os.walk 默认不跟随），按链接目标记一行，不得漏记
        fns = list(fns) + [d for d in dns if os.path.islink(os.path.join(dp, d))]
        dns[:] = sorted(d for d in dns if d != ".git" and not (rel_dp == "." and d == "lib")
                        and not os.path.islink(os.path.join(dp, d)))
        for fn in fns:
            p = os.path.join(dp, fn)
            rel = os.path.relpath(p, root).replace(os.sep, "/")
            if os.path.islink(p):
                data = ("symlink:" + os.readlink(p)).encode()
            else:
                data = open(p, "rb").read()
            rows.append(rel.encode() + b"\0" + hashlib.sha256(data).hexdigest().encode() + b"\n")
    return hashlib.sha256(b"".join(sorted(rows))).hexdigest()

bad = []
if os.path.isdir("lib"):
    extra = sorted(d for d in os.listdir("lib") if f"lib/{d}" not in lock and not d.startswith(".provision-"))
    if extra:
        bad += [f"lib/{d}: foundry.lock 之外的目录（删除）" for d in extra]
for path in sorted(lock):
    want, url = pins[path]
    tag, rev = lock[path]["tag"]["name"], lock[path]["tag"]["rev"]
    have = tree_digest(path) if os.path.isdir(path) else None
    if have == want and nested_lib_files(path):
        have = "nested-lib-files"
    if have == want:
        print(f"OK    {path} {tag} ({rev[:12]}) tree={want[:16]}")
        continue
    if mode == "verify":
        why = "缺失" if have is None else ("依赖自带 lib/ 下有文件" if have == "nested-lib-files" else f"tree {have[:16]} != 钉值 {want[:16]}")
        bad.append(f"{path}: {why}")
        continue
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    tmp = tempfile.mkdtemp(prefix=".provision-", dir=os.path.dirname(path) or ".")
    try:
        dst = os.path.join(tmp, "src")
        subprocess.run(["git", "clone", "-q", "--depth", "1", "--branch", tag, "--", url, dst], check=True)
        head = subprocess.check_output(["git", "-C", dst, "rev-parse", "HEAD"], text=True).strip()
        if head != rev:
            sys.exit(f"{path}: {tag} 解析到 {head}，foundry.lock 钉 {rev}（标签被改写？拒装）")
        shutil.rmtree(os.path.join(dst, ".git"))
        got = tree_digest(dst)
        if got != want:
            sys.exit(f"{path}: 内容树 {got} != deps.sha256 钉值 {want}（拒装）")
        if os.path.lexists(path):
            shutil.rmtree(path)
        os.replace(dst, path)
        print(f"INST  {path} {tag} ({rev[:12]}) tree={want[:16]}")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
if bad:
    for b in bad:
        print(f"MISS  {b}")
    print("ENV: forge 依赖未按 foundry.lock 供给 —— 在门禁主机上执行 "
          "NiuMeta-Open-Source-Gateway/contracts/provision_deps.sh（需联网），再重跑门禁")
    sys.exit(1)
PY
