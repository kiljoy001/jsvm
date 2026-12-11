#!/usr/bin/env python3
"""Pack the Unicode property data the RegExp engine needs for \\p{...}.

	gen_regexprops.py [test262-root] [output]

The generated tests under test/built-ins/RegExp/property-escapes/generated
enumerate, for every supported property (and every alias of it), the exact
code points that match and that do not.  This script reads those lists and
writes one table:

	magic "RXP1"
	u32 count
	count * { u16 namelen, name, u32 record offset }
	record: u32 nranges, nranges * { u32 first, u32 last }

The names are the strings that appear between the braces of a \\p{...} (or
\\P{...}) escape in the tests, so the matcher can look them up verbatim.
"""
import json
import os
import re
import struct
import sys

MAGIC = b"RXP1"
GENERATED = "test/built-ins/RegExp/property-escapes/generated"


def parse_symbols(src, name):
    """Return the list of (first,last) ranges of `const <name> = buildString`."""
    m = re.search(r"const %s = buildString\(\{(.*?)\n\}\);" % name, src, re.S)
    if not m:
        return None
    body = m.group(1)
    ranges = []
    lone = re.search(r"loneCodePoints:\s*\[(.*?)\]", body, re.S)
    if lone:
        for value in re.findall(r"0x([0-9A-Fa-f]+)", lone.group(1)):
            cp = int(value, 16)
            ranges.append((cp, cp))
    rng = re.search(r"ranges:\s*\[(.*?)\n  \]", body, re.S)
    if rng:
        for lo, hi in re.findall(
                r"\[0x([0-9A-Fa-f]+),\s*0x([0-9A-Fa-f]+)\]", rng.group(1)):
            ranges.append((int(lo, 16), int(hi, 16)))
    return ranges


def normalise(ranges):
    ranges = sorted(ranges)
    out = []
    for lo, hi in ranges:
        if out and lo <= out[-1][1] + 1:
            if hi > out[-1][1]:
                out[-1] = (out[-1][0], hi)
        else:
            out.append((lo, hi))
    return out


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "/home/scott/Repo/test262"
    dst = sys.argv[2] if len(sys.argv) > 2 else "regexprops"
    gen = os.path.join(root, GENERATED)

    table = {}
    files = 0
    for name in sorted(os.listdir(gen)):
        if not name.endswith(".js"):
            continue
        path = os.path.join(gen, name)
        src = open(path, encoding="utf-8").read()
        match = parse_symbols(src, "matchSymbols")
        if match is None:
            print("no matchSymbols in", name, file=sys.stderr)
            continue
        match = normalise(match)
        files += 1
        aliases = set(re.findall(r"\\[pP]\{([^}]*)\}", src))
        if not aliases:
            print("no property escapes in", name, file=sys.stderr)
        for alias in aliases:
            if alias in table and table[alias] != match:
                print("conflicting data for", alias, file=sys.stderr)
            table[alias] = match

    names = sorted(table)
    records = []
    for alias in names:
        ranges = table[alias]
        blob = bytearray(struct.pack(">I", len(ranges)))
        for lo, hi in ranges:
            blob += struct.pack(">II", lo, hi)
        records.append((alias, bytes(blob)))

    head_len = len(MAGIC) + 4
    index_len = sum(2 + len(a.encode()) + 4 for a, _ in records)
    base = head_len + index_len
    body = bytearray()
    offsets = []
    for alias, blob in records:
        offsets.append(base + len(body))
        body += blob

    with open(dst, "wb") as f:
        f.write(MAGIC)
        f.write(struct.pack(">I", len(records)))
        for (alias, _), off in zip(records, offsets):
            raw = alias.encode()
            f.write(struct.pack(">H", len(raw)))
            f.write(raw)
            f.write(struct.pack(">I", off))
        f.write(body)

    nrange = sum(len(table[a]) for a in names)
    print("%s: %d files, %d aliases, %d ranges, %d bytes" %
          (dst, files, len(names), nrange, os.path.getsize(dst)))


if __name__ == "__main__":
    main()
