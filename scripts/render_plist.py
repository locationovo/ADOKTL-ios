#!/usr/bin/env python3
import os
import pathlib
import re
import sys


def main() -> int:
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} <template> <output>", file=sys.stderr)
        return 2
    tpl_path = pathlib.Path(sys.argv[1])
    out_path = pathlib.Path(sys.argv[2])
    text = tpl_path.read_text(encoding="utf-8")

    def repl(m: "re.Match[str]") -> str:
        return os.environ.get(m.group(1), "")

    out = re.sub(r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}", repl, text)
    out_path.write_text(out, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
