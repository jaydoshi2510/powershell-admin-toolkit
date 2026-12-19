#!/usr/bin/env python3
"""Static safety and quality checks for the PowerShell scripts.

These scripts target Windows, and PowerShell is not always available in
the environment where this repository is edited (for example, a Linux
CI runner without pwsh). This checker therefore verifies, without
executing any PowerShell, that every script:

  * exists and is non-empty
  * has comment-based help (.SYNOPSIS, .DESCRIPTION, .EXAMPLE)
  * declares [CmdletBinding()] and a param block
  * contains error handling (try / catch)
  * contains no destructive or state-changing cmdlets
  * has balanced braces, parentheses, and brackets
  * contains nothing that looks like a hard-coded secret

It is a static check, not a substitute for running the scripts on
Windows. See the "Testing" section of the README.

Usage:
    python3 tests/Test-Scripts.py

Exit code 0 means every check passed; 1 means at least one failed.
"""

import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SCRIPTS_DIR = REPO_ROOT / "scripts"

EXPECTED_SCRIPTS = [
    "Get-SystemInfo.ps1",
    "Get-DiskHealth.ps1",
    "Get-ServiceStatus.ps1",
    "Get-UserInfo.ps1",
    "Get-NetworkInfo.ps1",
]

# Verbs that change system state. None of these may appear as a cmdlet
# anywhere in a script, including comments, so the read-only promise
# stays easy to audit with a plain text search.
BANNED_VERBS = [
    "Remove", "Stop", "Set", "New", "Restart", "Disable", "Enable",
    "Clear", "Add", "Install", "Uninstall", "Start", "Rename",
    "Move", "Copy", "Register", "Unregister", "Suspend", "Resume",
]
BANNED_CMDLET = re.compile(
    r"\b(?:" + "|".join(BANNED_VERBS) + r")-[A-Z][A-Za-z]*"
)

# Patterns that suggest a credential was pasted into a script.
SECRET_PATTERNS = [
    re.compile(r"(?i)password\s*=\s*['\"][^'\"]+['\"]"),
    re.compile(r"(?i)api[_-]?key\s*=\s*['\"][^'\"]+['\"]"),
    re.compile(r"(?i)secret\s*=\s*['\"][^'\"]+['\"]"),
    re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
]

REQUIRED_MARKERS = [
    (".SYNOPSIS", "comment-based help synopsis"),
    (".DESCRIPTION", "comment-based help description"),
    (".EXAMPLE", "comment-based help example"),
    ("[CmdletBinding()]", "CmdletBinding attribute"),
    ("param(", "param block"),
    ("try {", "try block for error handling"),
    ("catch {", "catch block for error handling"),
]


def check_balanced(text: str) -> list[str]:
    """Naive balance check, ignoring delimiters inside quoted strings."""
    problems = []
    pairs = {"{": "}", "(": ")", "[": "]"}
    closers = {v: k for k, v in pairs.items()}
    stack: list[str] = []
    in_single = in_double = False
    previous = ""
    for char in text:
        if char == "'" and not in_double and previous != "`":
            in_single = not in_single
        elif char == '"' and not in_single and previous != "`":
            in_double = not in_double
        elif not in_single and not in_double:
            if char in pairs:
                stack.append(char)
            elif char in closers:
                if not stack or stack[-1] != closers[char]:
                    problems.append(f"unbalanced delimiter near {char!r}")
                    return problems
                stack.pop()
        previous = char
    if stack:
        problems.append(f"unclosed delimiters: {''.join(stack)}")
    return problems


def check_script(path: Path) -> list[str]:
    problems: list[str] = []
    text = path.read_text(encoding="utf-8")

    if not text.strip():
        return ["file is empty"]

    for marker, label in REQUIRED_MARKERS:
        if marker not in text:
            problems.append(f"missing {label} ({marker})")

    for match in BANNED_CMDLET.finditer(text):
        line = text[: match.start()].count("\n") + 1
        problems.append(
            f"line {line}: state-changing cmdlet {match.group(0)!r} is not allowed"
        )

    for pattern in SECRET_PATTERNS:
        if pattern.search(text):
            problems.append(f"possible hard-coded secret matching {pattern.pattern!r}")

    problems.extend(check_balanced(text))
    return problems


def main() -> int:
    failures = 0

    if not SCRIPTS_DIR.is_dir():
        print(f"FAIL: scripts directory not found: {SCRIPTS_DIR}")
        return 1

    found = sorted(p.name for p in SCRIPTS_DIR.glob("*.ps1"))
    for name in EXPECTED_SCRIPTS:
        if name not in found:
            print(f"FAIL: expected script missing: scripts/{name}")
            failures += 1
    for name in found:
        if name not in EXPECTED_SCRIPTS:
            print(f"NOTE: extra script will also be checked: scripts/{name}")

    for name in found:
        problems = check_script(SCRIPTS_DIR / name)
        if problems:
            failures += 1
            print(f"FAIL: scripts/{name}")
            for problem in problems:
                print(f"      - {problem}")
        else:
            print(f"PASS: scripts/{name}")

    if failures:
        print(f"\n{failures} check(s) failed.")
        return 1

    print(f"\nAll {len(found)} script(s) passed the static checks.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
