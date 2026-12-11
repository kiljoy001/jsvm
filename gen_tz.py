#!/usr/bin/env python3
"""Pack the host's IANA time zone transitions into the table jsvm reads.

	gen_tz.py [zoneinfo-dir] [output]

Input is the compiled TZif database (RFC 8536), normally /usr/share/zoneinfo.
Output is a single big-endian file:

	magic "TZD1"
	u32 count
	count * { u16 namelen, name, u32 record offset }

	record: i32 initial offset, u32 transition count,
	        count * { i64 utc seconds, i32 offset, u8 isdst }

The records give the UTC offset in effect from each transition time until
the next one; before the first transition the initial offset applies.
"""
import os
import struct
import sys

MAGIC = b"TZD1"


def parse_tzif(path):
    """Return (initial_offset, [(at, offset, isdst), ...]) for a TZif file."""
    with open(path, "rb") as f:
        data = f.read()

    def header(at):
        if data[at:at + 4] != b"TZif":
            raise ValueError("not a TZif file: " + path)
        version = data[at + 4:at + 5]
        counts = struct.unpack(">6I", data[at + 20:at + 44])
        return version, counts, at + 44

    version, (isutcnt, isstdcnt, leapcnt, timecnt, typecnt,
              charcnt), pos = header(0)
    # skip the version 1 block
    v1 = timecnt * 5 + typecnt * 6 + charcnt + leapcnt * 8 + isstdcnt + isutcnt
    pos += v1

    if version in (b"2", b"3", b"4"):
        _, (isutcnt, isstdcnt, leapcnt, timecnt, typecnt,
            charcnt), pos = header(pos)
        times = struct.unpack(">%dq" % timecnt, data[pos:pos + 8 * timecnt])
        pos += 8 * timecnt
        idx = struct.unpack(">%dB" % timecnt, data[pos:pos + timecnt])
        pos += timecnt
    else:
        times = struct.unpack(">%di" % timecnt, data[pos:pos + 4 * timecnt])
        pos += 4 * timecnt
        idx = struct.unpack(">%dB" % timecnt, data[pos:pos + timecnt])
        pos += timecnt

    types = []
    for _ in range(typecnt):
        gmtoff, isdst, _abbr = struct.unpack(">iBB", data[pos:pos + 6])
        pos += 6
        types.append((gmtoff, isdst))

    # RFC 8536: with no transition yet, use the first standard-time type,
    # otherwise the first type.
    initial = types[0][0]
    for off, isdst in types:
        if isdst == 0:
            initial = off
            break

    out = []
    for at, ti in zip(times, idx):
        if ti >= len(types):
            raise ValueError("bad type index in " + path)
        off, isdst = types[ti]
        out.append((at, off, isdst))
    return initial, out


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "/usr/share/zoneinfo"
    dst = sys.argv[2] if len(sys.argv) > 2 else "tzdata.b"

    names = []
    for root, dirs, files in os.walk(src):
        dirs[:] = [d for d in dirs if d not in ("posix", "right")]
        for name in files:
            path = os.path.join(root, name)
            rel = os.path.relpath(path, src)
            top = rel.split(os.sep)[0]
            toplevel = os.sep not in rel
            if not toplevel and top not in (
                    "Africa", "America", "Antarctica", "Arctic",
                    "Asia", "Atlantic", "Australia", "Brazil",
                    "Canada", "Chile", "Etc", "Europe", "Indian",
                    "Mexico", "Pacific", "US"):
                continue
            if name.endswith((".tab", ".list", ".zi")) or name in (
                    "iso3166.tab", "zone.tab", "zone1970.tab"):
                continue
            try:
                parse_tzif(path)
            except (ValueError, struct.error):
                continue
            names.append(rel.replace(os.sep, "/"))
    names.sort()
    name_set = set(names)

    # Links (aliases) are symlinks in the host database; the primary name is
    # the link target. Temporal compares zones by primary identifier while it
    # preserves the identifier that was given, so keep the mapping separate.
    links = {}
    for name in names:
        path = os.path.join(src, name.replace("/", os.sep))
        real = os.path.relpath(os.path.realpath(path), src)
        real = real.replace(os.sep, "/")
        if real != name and real in name_set:
            links[name] = real
    # the UTC family shares the primary identifier UTC (ECMA-402 canonical-tz)
    for alias in ("Etc/GMT", "Etc/UTC", "Etc/Universal", "Etc/Zulu",
                  "GMT", "Universal", "Zulu", "Z", "UTC"):
        links[alias] = "UTC"

    records = []
    for name in names:
        initial, trans = parse_tzif(os.path.join(src, name))
        records.append((name, initial, trans))

    with open(dst + ".links", "w", encoding="utf-8") as f:
        for alias in sorted(links):
            f.write("%s %s\n" % (alias, links[alias]))

    # lay out names first so the reader can binary-search without a seek
    head_len = len(MAGIC) + 4
    index_len = sum(2 + len(n.encode()) + 4 for n, _, _ in records)
    body = bytearray()
    offsets = []
    base = head_len + index_len
    for name, initial, trans in records:
        offsets.append(base + len(body))
        body += struct.pack(">iI", initial, len(trans))
        for at, off, isdst in trans:
            body += struct.pack(">qiB", at, off, isdst)

    with open(dst, "wb") as f:
        f.write(MAGIC)
        f.write(struct.pack(">I", len(records)))
        for (name, _, _), off in zip(records, offsets):
            raw = name.encode()
            f.write(struct.pack(">H", len(raw)))
            f.write(raw)
            f.write(struct.pack(">I", off))
        f.write(body)

    ntrans = sum(len(t) for _, _, t in records)
    print("%s: %d zones, %d transitions, %d bytes" %
          (dst, len(records), ntrans, os.path.getsize(dst)))


if __name__ == "__main__":
    main()
