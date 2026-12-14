#!/usr/bin/env python3
"""Run the brief's sample scenario through src/ and compare with the brief.

tests/driver.asm replaces event_loop, so MARS runs with no keyboard or clock.

Command:
    python3 tests/sample_test.py path/to/Mars.jar
"""
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG = "2\n20\n8\n"                       # PDR, MBC, IBC
SCRIPT = "...C 6\n.S 3\n.D 2\n.T 2\n.C 30\n........T 3\n.R\n.Q\n"
SKIP = ("Enter ", "Command (", "[t=")         # prompts, and telemetry the brief skips


def run(jar):
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        for f in (ROOT / "src").glob("*.asm"):
            text = f.read_text(encoding="utf-8")
            if f.name == "loop.asm":
                text = re.sub(r"\bevent_loop\b", "event_loop_unused", text)
            (tmp / f.name).write_text(text, encoding="utf-8")
        script = SCRIPT.replace("\n", "\\n")
        driver = (ROOT / "tests" / "driver.asm").read_text(encoding="utf-8")
        driver = driver.replace(".space 512", f'.asciiz "{script}"')
        (tmp / "driver.asm").write_text(driver, encoding="utf-8")
        java = os.environ.get("JAVA", "java")
        result = subprocess.run(
            [java, "-Djava.awt.headless=true", "-jar", str(Path(jar).resolve()),
             "nc", "p", "se1", "ae1", "1000000", "main.asm"],
            cwd=tmp, input=CONFIG, capture_output=True, text=True, timeout=120)
    if result.returncode != 0:
        sys.exit(f"MARS failed:\n{result.stdout}{result.stderr}")
    return [line.rstrip() for line in result.stdout.splitlines()]


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    got = run(sys.argv[1])
    want = (ROOT / "tests" / "sample_expected.txt").read_text(encoding="utf-8").splitlines()

    # 1. Every expected line appears, in order (telemetry in between is allowed).
    rest = iter(got)
    missing = next(([line] for line in want if not any(line == g for g in rest)), [])
    # 2. No extra messages: everything else must be a prompt, telemetry or blank.
    messages = [g for g in got if g and not g.startswith(SKIP)]
    extra = [m for m in messages if m not in want]

    if missing or extra:
        print("Sample scenario does NOT match the brief.")
        for line in missing:
            print(f"  first missing or out-of-order line: {line!r}")
        for line in extra:
            print(f"  unexpected line: {line!r}")
        print("\nFull output:\n" + "\n".join(got))
        sys.exit(1)
    print(f"Sample scenario matches the brief ({len(want)} lines).")


if __name__ == "__main__":
    main()
