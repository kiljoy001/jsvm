#!/bin/sh
# Build the QuickJS front end and the Limbo bytecode reader.
#
#	build.sh		qjsbc, qjsfix, jsmeta.dis, jsdump.dis
#
# The oracle tools are separate, because they need extra defines:
#	qjsrd	-DDUMP_READ_OBJECT	qjsrd.c
#	qjstab	-DDUMP_BYTECODE		qjstab.c	(opcode table)
#	qjsdis	-DDUMP_BYTECODE		qjsbc.c		(reference disassembly)
set -e
cd "$(dirname "$0")"

Q=${QUICKJS:-/home/scott/Repo/quickjs-2025-09-13}
LIMBO=${LIMBO:-/home/scott/Repo/limbo-caldav/.ref/infernode-bin/limbo}
MODULE=${MODULE:-/home/scott/Repo/limbo-caldav/.ref/infernode-bin/module}
DEST=${DEST:-/tmp/opencode/infernode-run/dis}

CC=${CC:-gcc}
CFLAGS="-O1 -DCONFIG_VERSION=\"2025-09-13\" -I$Q"
LIBS="$Q/quickjs.c $Q/cutils.c $Q/libregexp.c $Q/libunicode.c $Q/dtoa.c -lm -lpthread"

$CC $CFLAGS -o qjsbc qjsbc.c $LIBS
$CC $CFLAGS -o qjsfix qjsfix.c $LIBS

# the opcode table comes from QuickJS's own description table
# (qjstab includes quickjs.c, so it links only the support files)
$CC $CFLAGS -DDUMP_BYTECODE=1 -o qjstab qjstab.c \
	$Q/cutils.c $Q/libregexp.c $Q/libunicode.c $Q/dtoa.c -lm -lpthread
./qjstab > ops.txt

python3 genmeta.py jsmeta.b
$LIMBO -I "$MODULE" -I . -o "$DEST/jsmeta.dis" jsmeta.b
$LIMBO -I "$MODULE" -I . -o "$DEST/jsread.dis" jsread.b
$LIMBO -I "$MODULE" -I . -o "$DEST/jscomp.dis" jscomp.b
$LIMBO -I "$MODULE" -I . -o "$DEST/jsdump.dis" jsdump.b
$LIMBO -I "$MODULE" -I . -o "$DEST/jsbc.dis" jsbc.b
$LIMBO -I "$MODULE" -I . -o "$DEST/jsvm.dis" jsvm.b

# time zone transitions and Unicode property ranges read at run time
RUN=$(dirname "$DEST")
if [ -d "$RUN/lib" ] && [ -f regexprops ]; then
	cp regexprops "$RUN/lib/regexprops"
fi
if [ -d "$RUN/lib" ] && [ -d /usr/share/zoneinfo ]; then
	python3 gen_tz.py /usr/share/zoneinfo "$RUN/lib/tzdata"
elif [ -d "$RUN/lib" ] && [ ! -f "$RUN/lib/tzdata" ]; then
	echo "build.sh: no /usr/share/zoneinfo; named time zones will fall back to UTC"
fi

echo "built qjsbc qjsfix and $DEST/{jsmeta,jsread,jscomp,jsdump,jsvm}.dis"
