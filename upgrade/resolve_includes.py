#!/usr/bin/env python3
"""Resolves conflict blocks that are only #include lines (or blank lines) on both sides by keeping
both sides (ours first, then the lines of theirs that ours does not already have).
Any other block is left exactly as git wrote it. Usage: resolve_includes.py FILE...
Prints "<file>: resolved N, left M"; the exit code is always 0."""
import sys


def only_includes(lines):
    return all(l.strip() == "" or l.lstrip().startswith("#include") for l in lines)


def process(text):
    lines = text.split("\n")
    out, i, resolved, left = [], 0, 0, 0
    while i < len(lines):
        if lines[i].startswith("<<<<<<< "):
            j = i + 1
            ours = []
            while j < len(lines) and not lines[j].startswith("======="):
                ours.append(lines[j])
                j += 1
            k = j + 1
            theirs = []
            while k < len(lines) and not lines[k].startswith(">>>>>>> "):
                theirs.append(lines[k])
                k += 1
            if k >= len(lines):  # broken block: do not touch
                out.extend(lines[i:])
                left += 1
                break
            if only_includes(ours) and only_includes(theirs):
                seen = {l.strip() for l in ours if l.strip()}
                merged = list(ours)
                for l in theirs:
                    if l.strip() and l.strip() not in seen:
                        merged.append(l)
                        seen.add(l.strip())
                out.extend(merged)
                resolved += 1
            else:
                out.extend(lines[i:k + 1])
                left += 1
            i = k + 1
        else:
            out.append(lines[i])
            i += 1
    return "\n".join(out), resolved, left


for path in sys.argv[1:]:
    try:
        with open(path, "r", encoding="utf-8", newline="") as handle:
            text = handle.read()
    except (OSError, UnicodeDecodeError) as error:
        print(f"{path}: skipped ({error})")
        continue
    new, resolved, left = process(text)
    if resolved:
        with open(path, "w", encoding="utf-8", newline="") as handle:
            handle.write(new)
    print(f"{path}: resolved {resolved}, left {left}")
