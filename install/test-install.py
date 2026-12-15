#!/usr/bin/env python3
"""Static checks for the ctxbox installer scripts.

These run on any host with bash and python3; they validate syntax and
hardening invariants without executing the Ubuntu-only installers.
"""
import re
import subprocess
import sys
from pathlib import Path

INSTALL_DIR = Path(__file__).resolve().parent
REPO_ROOT = INSTALL_DIR.parent
INSTALL_SH = REPO_ROOT / "install.sh"

SCRIPTS = sorted(INSTALL_DIR.glob("*.sh")) + [INSTALL_SH]

failures = []


def check(condition, message):
    if not condition:
        failures.append(message)


def read(path):
    return path.read_text()


# 1. Every script must parse under bash -n.
for script in SCRIPTS:
    result = subprocess.run(
        ["bash", "-n", str(script)], capture_output=True, text=True
    )
    check(result.returncode == 0, f"bash -n failed for {script.name}: {result.stderr.strip()}")

install_sh = read(INSTALL_SH)

# 2. The entrypoint must fail fast and clean up temp dirs.
check("set -Eeuo pipefail" in install_sh, "install.sh must enable strict error handling")
check('source "$SCRIPT_DIR/install/common.sh"' in install_sh, "install.sh must source install/common.sh")
check("trap ctxbox_cleanup EXIT" in install_sh, "install.sh must register the temp-dir cleanup trap")

# 3. common.sh must provide the shared helpers.
common = read(INSTALL_DIR / "common.sh")
for helper in ("ctxbox_make_temp_dir", "ctxbox_download", "ctxbox_verify_sha256", "ctxbox_clone_or_skip"):
    check(re.search(rf"^{helper}\(\)", common, re.M) is not None, f"common.sh missing helper: {helper}")

# 4. Every script that downloads must also verify checksums.
for script in SCRIPTS:
    text = read(script)
    if "ctxbox_download" in text:
        check(
            "ctxbox_verify_sha256" in text,
            f"{script.name} downloads files but never verifies a checksum",
        )

# 5. Pinned binary releases must carry a checksum constant.
for name in ("lazygit.sh", "lazydocker.sh", "docker.sh", "fonts.sh"):
    text = read(INSTALL_DIR / name)
    check(re.search(r"_SHA256=\"[0-9a-f]{64}\"", text) is not None,
          f"{name} must pin a 64-char SHA256 for its download")

# 6. Installers must not mutate the caller's working directory. Subshell
#    '( cd ... )' blocks are contained and allowed; bare 'cd', 'cd -', and
#    cd into $HOME/~ are not.
for script in SCRIPTS:
    text = read(script)
    bad_cd = re.findall(r'^\s*cd(?:\s+--)?\s*(?:$|-\s|~|\$HOME|"\$HOME|/)', text, re.M)
    check(not bad_cd, f"{script.name} changes the working directory: {bad_cd}")

# 7. Git clones must be rerun-safe. The ctxbox_clone_or_skip helper itself
#    contains the single allowed 'git clone'.
for script in SCRIPTS:
    text = read(script)
    lines = text.splitlines()
    helper_lines = set()
    in_helper = False
    for i, line in enumerate(lines):
        if line.startswith("ctxbox_clone_or_skip()"):
            in_helper = True
        elif in_helper and line == "}":
            in_helper = False
        if in_helper:
            helper_lines.add(i)
    bare_clones = [
        line.strip()
        for i, line in enumerate(lines)
        if i not in helper_lines and re.match(r"^\s*git clone\b", line)
    ]
    check(not bare_clones, f"{script.name} uses bare 'git clone' (not rerun-safe): {bare_clones}")

# 8. typora.sh is a standalone helper and must not contain dead code.
typora = read(INSTALL_DIR / "typora.sh")
check("exit 0" not in typora, "typora.sh contains a mid-file 'exit 0' (dead code)")
check("88/.config" not in typora, "typora.sh still hardcodes a snap revision path")

# 9. install.sh must source every installer except the standalone helpers.
standalone = {"common.sh", "typora.sh", "test-install.py"}
for script in sorted(INSTALL_DIR.glob("*.sh")):
    if script.name in standalone:
        continue
    check(
        f'source "$SCRIPT_DIR/install/{script.name}"' in install_sh,
        f"install.sh does not source {script.name}",
    )

if failures:
    for failure in failures:
        print(f"FAIL: {failure}", file=sys.stderr)
    sys.exit(1)

print("Installer script checks passed.")
