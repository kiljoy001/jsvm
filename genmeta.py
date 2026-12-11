#!/usr/bin/env python3
# Generate jsmeta.b from quickjs-atom.h and quickjs-opcode.h.
#
# The reader needs the two tables QuickJS assumes the host provides:
# the builtin atom strings (ids 1..JS_ATOM_END-1) and the opcode table
# (name, size in bytes, operand format).
import re, sys

Q = "/home/scott/Repo/quickjs-2025-09-13"

atoms = []
for line in open(Q + "/quickjs-atom.h"):
    m = re.match(r'^DEF\((\w+),\s*"([^"]*)"\)', line)
    if m:
        atoms.append(m.group(2))

fmts = []
for line in open(Q + "/quickjs-opcode.h"):
    m = re.match(r'^FMT\((\w+)\)', line)
    if m:
        fmts.append(m.group(1))

ops = []
tempstart = tempend = 0
for line in open("ops.txt"):
    if line.startswith("#"):
        m = re.search(r'OP_COUNT=(\d+) TEMP_START=(\d+) TEMP_END=(\d+)', line)
        if m:
            tempstart, tempend = int(m.group(2)), int(m.group(3))
        continue
    f = line.split()
    if len(f) == 4:
        ops.append((f[1], int(f[2]), fmts[int(f[3])]))

def q(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

# jsmeta.m: the interface
m = []
m.append("JsMeta: module")
m.append("{")
m.append("\tPATH:\tcon \"/dis/jsmeta.dis\";")
m.append(f"\tAtomEnd:\tcon {len(atoms)+1};")
m.append(f"\tNOps:\tcon {len(ops)};")
m.append(f"\tTempStart:\tcon {tempstart};")
m.append(f"\tTempEnd:\tcon {tempend};")
m.append("\tinit:\tfn();")
m.append("\tatom:\tfn(i: int): string;")
m.append("\topname:\tfn(i: int): string;")
m.append("\topsize:\tfn(i: int): int;")
m.append("\topfmt:\tfn(i: int): string;")
m.append("};")
m.append("")
open("jsmeta.m", "w").write("\n".join(m))

out = []
out.append("implement JsMeta;")
out.append("")
out.append("include \"jsmeta.m\";")
out.append("")
out.append("alist: array of string;")
out.append("onames: array of string;")
out.append("osizes: array of int;")
out.append("ofmts: array of string;")
out.append("")
out.append("init()")
out.append("{")
out.append("\talist = array[] of {")
for i in range(0, len(atoms), 6):
    out.append("\t\t" + ", ".join(q(a) for a in atoms[i:i+6]) + ",")
out.append("\t};")
out.append("\tonames = array[] of {")
for i in range(0, len(ops), 4):
    out.append("\t\t" + ", ".join(q(o[0]) for o in ops[i:i+4]) + ",")
out.append("\t};")
out.append("\tosizes = array[] of {")
for i in range(0, len(ops), 12):
    out.append("\t\t" + ", ".join(str(o[1]) for o in ops[i:i+12]) + ",")
out.append("\t};")
out.append("\tofmts = array[] of {")
for i in range(0, len(ops), 6):
    out.append("\t\t" + ", ".join(q(o[2]) for o in ops[i:i+6]) + ",")
out.append("\t};")
out.append("}")
out.append("")
out.append("atom(i: int): string")
out.append("{")
out.append("\tif(i <= 0 || i > len alist)")
out.append("\t\treturn \"\";")
out.append("\treturn alist[i-1];")
out.append("}")
out.append("")
out.append("# short_opcode_info: temporary ids collide with final ones")
out.append("opidx(i: int): int")
out.append("{")
out.append(f"\tif(i >= {tempstart})")
out.append(f"\t\treturn i + ({tempend} - {tempstart});")
out.append("\treturn i;")
out.append("}")
out.append("")
out.append("opname(i: int): string")
out.append("{")
out.append("\tj := opidx(i);")
out.append("\tif(j < 0 || j >= len onames)")
out.append("\t\treturn \"?\";")
out.append("\treturn onames[j];")
out.append("}")
out.append("")
out.append("opsize(i: int): int")
out.append("{")
out.append("\tj := opidx(i);")
out.append("\tif(j < 0 || j >= len osizes)")
out.append("\t\treturn 1;")
out.append("\treturn osizes[j];")
out.append("}")
out.append("")
out.append("opfmt(i: int): string")
out.append("{")
out.append("\tj := opidx(i);")
out.append("\tif(j < 0 || j >= len ofmts)")
out.append("\t\treturn \"\";")
out.append("\treturn ofmts[j];")
out.append("}")
out.append("")

open(sys.argv[1] if len(sys.argv) > 1 else "jsmeta.b", "w").write("\n".join(out))
print(f"{len(atoms)} atoms, {len(ops)} opcodes")
