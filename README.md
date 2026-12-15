# jsvm — a JavaScript VM and compiler in Limbo

A JavaScript engine written in [Limbo](https://inferno-os.org/) for the Inferno /
Purgatorio Dis virtual machine. It includes a parser and compiler, a bytecode
serializer, and a bytecode interpreter exposed as standalone Limbo modules.

The latest recorded Test262 run in the commit history reports
`judged 47892 pass / 0 fail (all tests 52466 pass / 0 fail)`, and the in-tree
native Limbo bytecode compiler (`jsbc.b`) is validated against the parser and
directory suites. See the git log for the per-run breakdown.

## Components

| File | Role |
|---|---|
| `jsmeta.b`, `jsmeta.m` | Shared metadata and Unicode/object tables |
| `jsread.b`, `jsread.m` | Runtime values, objects, functions, bytecode reader/serializer |
| `jscomp.b`, `jscomp.m` | Lexer, parser, bytecode compiler, module compiler |
| `jsdump.b` | Bytecode disassembler |
| `jsbc.b` | Native Limbo JS bytecode compiler/serializer (`jsbc.dis`) |
| `jsvm.b` | Interpreter / VM entry point |
| `run262.py` | Test262 runner (compile + execute + parse-negative classification) |
| `genmeta.py`, `gen_regexprops.py`, `gen_tz.py` | Table/data generators |
| `qjsbc.c`, `qjsfix.c`, `qjsrd.c`, `qjstab.c` | Optional QuickJS tooling for bytecode oracle tests (QuickJS is not vendored) |

The `.b` files are Limbo source; compiled `.dis` files are build outputs and are
not tracked.

## Build

Requires an Inferno/Purgatorio `limbo` compiler and its module include
directory:

```sh
LIMBO=/path/to/purgatorio/Linux/386/bin/limbo \
MODULE=/path/to/purgatorio/module \
DEST=/tmp/jsvm/dis \
./build.sh
```

`LIMBO` defaults to `limbo` in `PATH`, `MODULE` defaults to the `module`
directory beside `LIMBO`, and `DEST` defaults to `${TMPDIR:-/tmp}/jsvm/dis`.
The build produces `jsmeta`, `jsread`, `jscomp`, `jsdump`, `jsbc`, and `jsvm`
`.dis` modules.

## Test262

The runner expects a Test262 checkout and an Inferno emulator root containing
`emu`, `/dis/sh.dis`, and the built modules:

```sh
TEST262_ROOT=/path/to/test262 \
JSVM_EMU_ROOT=/path/to/inferno-run \
python3 run262.py [--limit N] [--dirs dir1,dir2] [--jobs N]
```

The Test262 path can also be passed as the first positional argument. The
runner invokes the in-tree `jsbc.dis` by default; set `QJSBC` to the path of a
QuickJS-based `qjsbc` binary to use that compiler instead.

`JSVM_EMU_ROOT` must contain `emu`, `/dis/sh.dis`, `dis/jsvm.dis`,
`dis/jscomp.dis` and `dis/jsbc.dis`; the modules can be copied into its `/dis`
from the build output above.

## Status

Early-stage working port. The interpreter and compiler cover a large part of
ECMAScript and are driven by Test262; see the commit log for current pass
counts and open failures. The native Limbo `jsbc` compiler/serializer is the
newest piece of the front end.

## License

MIT — see [LICENSE](LICENSE). The optional QuickJS oracle tools in `qjs*.c`
require a separate QuickJS checkout (MIT licensed) to build.
