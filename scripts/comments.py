#!/usr/bin/env python3
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASELINE = os.path.join(ROOT, "scripts", "comments-baseline.txt")

C_LIKE = {".jsonc", ".swift", ".ts", ".js", ".mjs", ".cjs", ".css", ".xcconfig"}
JS_EXTENSIONS = (".ts", ".js", ".mjs", ".cjs")
HASH = {".sh", ".py", ".yml", ".yaml", ".toml"}
ASTRO = {".astro"}
NAMED = {"Makefile": "hash", ".gitignore": "hash", ".gitattributes": "hash", ".gitmodules": "hash"}
SKIPPED_PREFIXES = ("Vendor/", "scripts/comments-cases/")

DIRECTIVES = re.compile(
    r"^\s*(#!|#\s*shellcheck\b|#\s*macOS:|//\s*swift-tools-version|//\s*@ts-|/\*\s*eslint-|//\s*eslint-|///\s*<reference|#\s*-\*-|#\s*syntax=)|x-release-please-|@vite-ignore"
)

PINNED = re.compile(r"^\s*(-\s+)?uses:\s*\S+@[0-9a-f]{40}\s+#")


def kind_of(path):
    name = os.path.basename(path)
    if name in NAMED:
        return NAMED[name]
    ext = os.path.splitext(name)[1]
    if ext in C_LIKE:
        return "c"
    if ext in HASH:
        return "hash"
    if ext in ASTRO:
        return "astro"
    return None


def tracked_files():
    out = subprocess.check_output(["git", "ls-files"], cwd=ROOT, text=True)
    return [p for p in out.split("\n") if p and not p.startswith(SKIPPED_PREFIXES) and kind_of(p) and os.path.isfile(os.path.join(ROOT, p))]


REGEX_PRECEDERS = "(,=:[!&|?{};"
REGEX_KEYWORDS = ("return", "typeof", "case", "in", "of")


def starts_regex(line, j):
    if line[j] != "/" or line.startswith(("//", "/*"), j):
        return False
    before = line[:j].rstrip()
    if before == "" or before[-1] in REGEX_PRECEDERS:
        return True
    return re.search(r"\b(" + "|".join(REGEX_KEYWORDS) + r")$", before) is not None


def regex_end(line, j):
    k = j + 1
    in_class = False
    while k < len(line):
        ch = line[k]
        if ch == "\\":
            k += 2
            continue
        if in_class:
            if ch == "]":
                in_class = False
        elif ch == "[":
            in_class = True
        elif ch == "/":
            k += 1
            while k < len(line) and line[k].isalpha():
                k += 1
            return k
        k += 1
    return None


def scan_c(lines, swift, js):
    spans = []
    state = None
    raw_hashes = 0
    stack = []
    for i, line in enumerate(lines):
        j = 0
        n = len(line)
        while j < n:
            ch = line[j]
            if state == "block":
                end = line.find("*/", j)
                if end < 0:
                    spans.append((i, j, n))
                    j = n
                else:
                    spans.append((i, j, end + 2))
                    j = end + 2
                    state = None
                continue
            if state == "triple":
                end = line.find('"""' + "#" * raw_hashes, j)
                if end < 0:
                    j = n
                else:
                    j = end + 3 + raw_hashes
                    state = None
                continue
            if state == "`" and line.startswith("${", j):
                stack.append(0)
                state = None
                j += 2
                continue
            if state in ('"', "'", "`"):
                if ch == "\\" and raw_hashes == 0:
                    j += 2
                    continue
                if ch == state and line.startswith("#" * raw_hashes, j + 1):
                    j += 1 + raw_hashes
                    state = None
                    continue
                j += 1
                continue
            if stack and ch == "{":
                stack[-1] += 1
            elif stack and ch == "}":
                if stack[-1] == 0:
                    stack.pop()
                    state = "`"
                    j += 1
                    continue
                stack[-1] -= 1
            boundary = j == 0 or line[j - 1] in " \t"
            if boundary and line.startswith("//", j):
                spans.append((i, j, n))
                break
            if (boundary or line[j - 1] in "({") and line.startswith("/*", j):
                state = "block"
                continue
            if js and starts_regex(line, j):
                end = regex_end(line, j)
                if end is not None:
                    j = end
                    continue
            if swift and ch == "#":
                k = j
                while k < n and line[k] == "#":
                    k += 1
                if k < n and line[k] == '"':
                    raw_hashes = k - j
                    if line.startswith('"""', k):
                        state = "triple"
                        j = k + 3
                    else:
                        state = '"'
                        j = k + 1
                    continue
                j = k
                continue
            if ch == '"':
                raw_hashes = 0
                if swift and line.startswith('"""', j):
                    state = "triple"
                    j += 3
                else:
                    state = '"'
                    j += 1
                continue
            if not swift and ch in ("'", "`"):
                raw_hashes = 0
                state = ch
                j += 1
                continue
            j += 1
        if state in ('"', "'"):
            state = None
    return spans


def scan_hash(lines, path):
    spans = []
    heredoc = None
    yaml = path.endswith((".yml", ".yaml"))
    block_indent = None
    block_is_shell = False
    shell = not yaml and not path.endswith(".py")
    quote = None
    block_quote = None
    block_heredoc = None
    for i, line in enumerate(lines):
        stripped = line.strip()
        if heredoc is not None:
            if stripped == heredoc:
                heredoc = None
            continue
        if yaml:
            indent = len(line) - len(line.lstrip())
            if block_indent is not None:
                if stripped == "" or indent > block_indent:
                    if block_is_shell:
                        if block_heredoc is not None:
                            if stripped == block_heredoc:
                                block_heredoc = None
                            continue
                        if block_quote is None and stripped.startswith("#"):
                            spans.append((i, line.index("#"), len(line)))
                            continue
                        column, block_quote = inline_hash(line, block_quote, False)
                        if column is not None:
                            spans.append((i, column, len(line)))
                        opener = HEREDOC.search(line[:column] if column is not None else line)
                        if opener and block_quote is None:
                            block_heredoc = opener.group(1)
                    continue
                block_indent = None
                block_quote = None
                block_heredoc = None
            m = re.match(r"^(\s*)(-\s+)?([\w-]+):\s*[|>][-+]?\s*(#.*)?$", line)
            if m:
                block_indent = len(m.group(1)) + (len(m.group(2)) if m.group(2) else 0)
                block_is_shell = m.group(3) == "run"
        if not shell:
            quote = None
        if quote is None and stripped.startswith("#"):
            spans.append((i, line.index("#"), len(line)))
            continue
        m = HEREDOC.search(line)
        if m and shell:
            heredoc = m.group(1)
            continue
        column, quote = inline_hash(line, quote, yaml)
        if column is not None:
            spans.append((i, column, len(line)))
    return spans


YAML_SCALAR_STARTS = ":-[{,"
HEREDOC = re.compile(r"<<-?\s*['\"]?(\w+)['\"]?")


def opens_yaml_quote(line, j):
    before = line[:j].rstrip()
    return before == "" or before[-1] in YAML_SCALAR_STARTS


def inline_hash(line, quote, yaml):
    j = 0
    n = len(line)
    while j < n:
        ch = line[j]
        if quote:
            if ch == "\\" and quote == '"':
                j += 2
                continue
            if ch == quote:
                quote = None
        elif ch == "\\" and not yaml:
            j += 2
            continue
        elif ch in ("'", '"') and (not yaml or opens_yaml_quote(line, j)):
            quote = ch
        elif ch == "#" and j > 0 and line[j - 1] in " \t" and (j < 2 or line[j - 2] != "$"):
            return j, quote
        j += 1
    return None, quote


def scan_astro(lines):
    spans = []
    fence = [i for i, l in enumerate(lines) if l.strip() == "---"]
    front = (fence[0], fence[1]) if len(fence) >= 2 and fence[0] == 0 else None
    if front:
        for (i, a, b) in scan_c(lines[front[0] + 1 : front[1]], False, True):
            spans.append((i + front[0] + 1, a, b))
    start = front[1] + 1 if front else 0
    region = None
    region_start = 0
    in_html = False
    in_jsx = False
    for i in range(start, len(lines)):
        line = lines[i]
        low = line.strip().lower()
        if region is None and re.match(r"<(script|style)\b", low) and not low.endswith("/>"):
            region = "script" if low.startswith("<script") else "style"
            region_start = i + 1
            if re.search(r"</(script|style)>", low):
                region = None
            continue
        if region is not None:
            if re.match(r"</(script|style)>", low):
                for (k, a, b) in scan_c(lines[region_start:i], False, region == "script"):
                    spans.append((k + region_start, a, b))
                region = None
            continue
        j = 0
        while j < len(line):
            if in_html:
                end = line.find("-->", j)
                stop = len(line) if end < 0 else end + 3
                spans.append((i, j, stop))
                in_html = end < 0
                j = stop
                continue
            if in_jsx:
                end = line.find("*/}", j)
                stop = len(line) if end < 0 else end + 3
                spans.append((i, j, stop))
                in_jsx = end < 0
                j = stop
                continue
            if line.startswith("<!--", j):
                in_html = True
                continue
            if line.startswith("{/*", j):
                in_jsx = True
                continue
            j += 1
    return spans


def comment_spans(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        lines = f.read().split("\n")
    kind = kind_of(path)
    if kind == "c":
        spans = scan_c(lines, path.endswith(".swift"), path.endswith(JS_EXTENSIONS))
    elif kind == "hash":
        spans = scan_hash(lines, path)
    else:
        spans = scan_astro(lines)
    kept = [s for s in spans if not DIRECTIVES.search(lines[s[0]][s[1]:]) and not PINNED.match(lines[s[0]])]
    return lines, kept


def count(path):
    _, spans = comment_spans(path)
    return len({s[0] for s in spans})


def strip(path):
    lines, spans = comment_spans(path)
    if not spans:
        return 0
    by_line = {}
    for i, a, b in spans:
        by_line.setdefault(i, []).append((a, b))
    removed = set()
    out = list(lines)
    for i, cuts in by_line.items():
        text = lines[i]
        for a, b in sorted(cuts, reverse=True):
            text = text[:a] + text[b:]
        if text.strip() == "":
            removed.add(i)
        else:
            out[i] = text.rstrip()
    result = []
    for i, line in enumerate(out):
        if i in removed:
            continue
        if line.strip() == "" and i - 1 in removed:
            prev_kept = result[-1] if result else None
            if prev_kept is None or prev_kept.strip() == "" or prev_kept.rstrip().endswith(("{", "(", "[")):
                continue
        result.append(line)
    with open(os.path.join(ROOT, path), "w", encoding="utf-8") as f:
        f.write("\n".join(result))
    return len(by_line)


def read_baseline():
    base = {}
    if os.path.exists(BASELINE):
        with open(BASELINE, encoding="utf-8") as f:
            for row in f:
                if row.strip():
                    n, p = row.strip().split(" ", 1)
                    base[p] = int(n)
    return base


def write_baseline(counts):
    with open(BASELINE, "w", encoding="utf-8") as f:
        for p in sorted(counts):
            if counts[p]:
                f.write(f"{counts[p]} {p}\n")


def main(argv):
    mode = argv[1] if len(argv) > 1 else "--check"
    targets = argv[2:]
    files = tracked_files()
    if targets:
        files = [p for p in files if any(p == t or p.startswith(t.rstrip("/") + "/") for t in targets)]
    if mode == "--list":
        for p in files:
            lines, spans = comment_spans(p)
            for i in sorted({s[0] for s in spans}):
                print(f"{p}:{i + 1}: {lines[i].strip()}")
        return 0
    if mode == "--count":
        total = 0
        for p in files:
            n = count(p)
            if n:
                print(f"{n} {p}")
                total += n
        print(f"{total} total")
        return 0
    if mode == "--strip":
        total = sum(strip(p) for p in files)
        print(f"Removed comments from {total} lines")
        return 0
    base = read_baseline()
    counts = {p: count(p) for p in tracked_files()}
    if mode == "--update-baseline":
        raised = [p for p, n in counts.items() if n > base.get(p, 0)]
        if raised:
            print("Comments can't be added, only removed. These files have more than the baseline allows:")
            for p in raised:
                print(f"  {p}: {counts[p]} (baseline {base.get(p, 0)})")
            return 1
        write_baseline(counts)
        return 0
    over = [p for p, n in counts.items() if n > base.get(p, 0)]
    under = [p for p, n in base.items() if counts.get(p, 0) < n]
    if over:
        print("Shot bans code comments: name things so the code explains itself, and put the why in the feature's docs/architecture note (see the delete-comment skill). These files have comments over the baseline:")
        for p in over:
            print(f"  {p}: {counts[p]} (allowed {base.get(p, 0)})")
        print("List them with: scripts/comments.py --list <path>")
    if under:
        print("These files have fewer comments than the baseline. Lock that in with scripts/comments.py --update-baseline:")
        for p in under:
            print(f"  {p}: {counts.get(p, 0)} (baseline {base[p]})")
    return 1 if over or under else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
