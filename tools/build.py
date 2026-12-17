#!/usr/bin/env python3
"""Build merged.asm from src/

main.asm followed by the other modules alphabetically.

Commands:
    python3 tools/build.py           write merged.asm
    python3 tools/build.py --check   exit 1 if merged.asm does not match src/
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
OUT = ROOT / "merged.asm"

HEADER = (
    "# COMP0068 Coursework 2026/27\n"
    "# Planetary Rover Power Management Simulator\n"
    "# MIPS32 Assembly - MARS 4.5\n"
    "#\n"
    "# Enable extended instructions. Disable delayed branching and input popups.\n"
    "# Connect the Keyboard and Display MMIO Simulator to MIPS before running.\n"
    "# Enter the configuration in Run I/O, then type commands in the MMIO keyboard.\n"
    "# Type X to toggle extras. With extras on, I shows status and Q prints a report.\n"
)


def build():
    modules = sorted(SRC.glob("*.asm"), key=lambda p: (p.name != "main.asm", p.name))
    if not modules or modules[0].name != "main.asm":
        sys.exit("build: src/main.asm not found")
    parts = [HEADER]
    for path in modules:
        body = path.read_text(encoding="utf-8").rstrip() + "\n"
        parts.append("\n" + body)
    return "".join(parts)


def main():
    text = build()
    if "--check" in sys.argv[1:]:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            sys.exit("merged.asm does not match src/: run python3 tools/build.py")
        print("merged.asm matches src/")
        return
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"wrote {OUT.name} from {len(text.splitlines())} lines of src/")


if __name__ == "__main__":
    main()
