#!/bin/sh
# Build the standalone jsvm Limbo modules.
#
#	build.sh		jsmeta, jsread, jscomp, jsdump, jsbc, jsvm
#
# Environment:
#   LIMBO   Inferno/Purgatorio limbo compiler (default: limbo in PATH)
#   MODULE  module include directory (default: module beside LIMBO)
#   DEST    output directory for .dis modules (default: ${TMPDIR:-/tmp}/jsvm/dis)
set -e
cd "$(dirname "$0")"

LIMBO=${LIMBO:-limbo}
case "$LIMBO" in
/*) ;;
*) LIMBO=$(command -v "$LIMBO" 2>/dev/null || true) ;;
esac
if [ -z "$LIMBO" ] || [ ! -x "$LIMBO" ]; then
	echo "build.sh: set LIMBO to the Inferno/Purgatorio limbo compiler" >&2
	exit 1
fi
MODULE=${MODULE:-"$(dirname "$LIMBO")/module"}
if [ ! -d "$MODULE" ]; then
	echo "build.sh: set MODULE to the Inferno/Purgatorio module directory" >&2
	exit 1
fi
DEST=${DEST:-"${TMPDIR:-/tmp}/jsvm/dis"}
mkdir -p "$DEST"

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

echo "built $DEST/{jsmeta,jsread,jscomp,jsdump,jsbc,jsvm}.dis"
