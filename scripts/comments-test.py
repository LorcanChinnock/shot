#!/usr/bin/env python3
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import comments

CASES = os.path.join("scripts", "comments-cases")
MARKER = "HIT"


def main():
    failures = []
    for name in sorted(os.listdir(os.path.join(comments.ROOT, CASES))):
        path = os.path.join(CASES, name)
        lines, spans = comments.comment_spans(path)
        found = {s[0] for s in spans}
        expected = {i for i, line in enumerate(lines) if MARKER in line}
        for i in sorted(expected - found):
            failures.append(f"{path}:{i + 1}: missed: {lines[i].strip()}")
        for i in sorted(found - expected):
            failures.append(f"{path}:{i + 1}: not a comment: {lines[i].strip()}")
    for failure in failures:
        print(failure)
    if failures:
        print("scripts/comments.py misread the cases in scripts/comments-cases. Lines with HIT are comments; no other line is.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
