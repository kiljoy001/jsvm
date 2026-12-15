#!/usr/bin/env python3
"""
run262 - run test262 through qjsbc + jsvm.

    run262.py [test262-root] [--full] [--dirs a,b] [--limit N]
              [--jobs N] [--timeout S] [--verbose] [--slow S] [--json PATH]

Environment: TEST262_ROOT or the first argument, JSVM_EMU_ROOT (an Inferno
root containing emu, dis/sh.dis and the jsvm modules), JSVM_WORK for scratch
files, and QJSBC to use a QuickJS-based compiler instead of jsvm's jsbc.dis.

Each test read its frontmatter, gets `harness/assert.js` plus the
requested `harness/` includes, is compiled with qjsbc, and is run under
jsvm in emu.

Two kinds of test are kept apart in the summary:

  exec   the test must compile and run without an abort
  parse  phase: parse negative tests; the front end must reject them

There is no skip category: module, async and raw tests are compiled and
run like everything else, so a feature the VM does not have shows up as
a failure instead of silently disappearing from the denominator.

Failures are classified rather than flattened: compile errors, timeouts,
emu pool exhaustion and VM aborts all get their own counter, and every
failure is written to a JSON report (--json, default under /tmp).

Nothing aborts the run. A missing harness file, a source that is not
UTF-8, a compiler that hangs, an emulator that dies: each is turned into
a result for that test and the run continues.
"""
import concurrent.futures as futures
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get("TEST262_ROOT") or os.path.normpath(
    os.path.join(HERE, "..", "test262"))
EMU_ROOT = os.environ.get("JSVM_EMU_ROOT", "/tmp/opencode/infernode-run")
EMU = EMU_ROOT + "/emu"
QJSBC = os.environ.get("QJSBC", "")
WORK = os.environ.get("JSVM_WORK", "/tmp/opencode")
_wrcounter = 0
_wrlock = threading.Lock()


def _map_emu_path(path, scratch):
    ap = os.path.abspath(path)
    root = os.path.abspath(EMU_ROOT)
    if ap.startswith(root + os.sep):
        return "/" + ap[len(root) + 1:], False, None
    base = os.path.basename(ap)
    d = os.path.join(scratch, "in")
    os.makedirs(d, exist_ok=True)
    dst = os.path.join(d, base)
    shutil.copyfile(ap, dst)
    return "/" + os.path.relpath(dst, root), True, dst


def compile_jsbc(js_path, bc_path, is_module, timeout):
    """Compile a source file with the in-tree Limbo compiler.

    Returns (returncode, stdout, stderr) like subprocess.run.
    """
    if QJSBC:
        cmd = [QJSBC, js_path, bc_path]
        if is_module:
            cmd.append("-m")
        return subprocess.run(cmd, capture_output=True, text=True,
                              timeout=timeout)
    global _wrcounter
    with _wrlock:
        _wrcounter += 1
        ctr = _wrcounter
    scratch = os.path.join(EMU_ROOT, "tmp", "wr.%d.%d" % (os.getpid(), ctr))
    os.makedirs(scratch, exist_ok=True)
    try:
        gin, _, _f = _map_emu_path(js_path, scratch)
        ap = os.path.abspath(bc_path)
        root = os.path.abspath(EMU_ROOT)
        if ap.startswith(root + os.sep):
            gout = "/" + ap[len(root) + 1:]
            external = False
        else:
            gout = "/" + os.path.relpath(
                os.path.join(scratch, "out.bc"), root)
            external = True
        runargs = "/dis/jsbc.dis %s %s" % (gin, gout)
        if is_module:
            runargs += " -m"
        emu = os.path.join(EMU_ROOT, "emu")
        cr = subprocess.run(
            [emu, "-r", EMU_ROOT, "/dis/sh.dis", "-c", runargs],
            capture_output=True, text=True, timeout=timeout)
        allout = (cr.stdout or "") + "\n" + (cr.stderr or "")
        ok = "bytes of bytecode" in allout
        outfile = os.path.join(EMU_ROOT, gout.lstrip("/"))
        if external and os.path.exists(outfile):
            shutil.copyfile(outfile, bc_path)
        if ok:
            lines = [ln for ln in allout.splitlines()
                     if ln.strip() and not ln.startswith("fs: fsqid:")]
            return subprocess.CompletedProcess(
                cr.args, 0, "\n".join(lines) + "\n", "")
        lines = [ln for ln in allout.splitlines()
                 if ln.strip() and not ln.startswith("fs: fsqid:")]
        return subprocess.CompletedProcess(
            cr.args, 1, "", "\n".join(lines) + "\n")
    finally:
        try:
            shutil.rmtree(scratch)
        except Exception:
            pass

CORE_DIRS = [
    "test/language/literals",
    "test/language/expressions/addition",
    "test/language/expressions/subtraction",
    "test/language/expressions/multiplication",
    "test/language/expressions/division",
    "test/language/expressions/remainder",
    "test/language/expressions/unary",
    "test/language/expressions/relational",
    "test/language/expressions/equality",
    "test/language/expressions/logical",
    "test/language/expressions/conditional",
    "test/language/expressions/comma",
    "test/language/statements/if",
    "test/language/statements/while",
    "test/language/statements/do-while",
    "test/language/statements/for",
    "test/language/statements/block",
    "test/language/statements/break",
    "test/language/statements/continue",
]

FULL_DIRS = ["test/language", "test/built-ins", "test/intl402",
             "test/annexB", "test/staging"]

# generated stress suites whose inputs take far longer than a normal test
HEAVY = re.compile(r"/(property-escapes|unicodeSets)/generated/|/sort/stability-|/equals/canonical-not-equal")

_tls = threading.local()
# Generated RegExp stress tests are memory-bandwidth heavy: running too many
# concurrently makes each one exceed the heavy timeout and time out en masse.
_heavy_sem = threading.Semaphore(8)


def frontmatter(src):
    m = re.search(r"/\*---(.*?)---\*/", src, re.S)
    if not m:
        return ""
    return m.group(1).replace("\r\n", "\n").replace("\r", "\n")


def fields(fm, key):
    """List-valued frontmatter, either inline or as a YAML block list."""
    m = re.search(r"^\s*" + key + r":\s*\[(.*?)\]", fm, re.M | re.S)
    if m:
        return [x.strip() for x in m.group(1).split(",") if x.strip()]
    m = re.search(r"^\s*" + key + r":\s*\n((?:[ \t]+-[^\n]*\n?)+)", fm, re.M)
    if m:
        out = []
        for line in m.group(1).splitlines():
            line = line.strip()
            if line.startswith("-"):
                out.append(line[1:].strip())
        return out
    return []


def has_key(fm, key):
    return re.search(r"^\s*" + key + r":", fm, re.M) is not None


def find_tests(paths):
    out = []
    for p in paths:
        p = os.path.join(ROOT, p)
        if os.path.isfile(p):
            out.append(p)
            continue
        for dirpath, _, files in os.walk(p):
            for f in sorted(files):
                if f.endswith(".js") and not f.endswith("_FIXTURE.js"):
                    out.append(os.path.join(dirpath, f))
    return sorted(out)


def worker_files():
    """One source/blob pair per worker thread, so --jobs can write freely."""
    if not hasattr(_tls, "js"):
        tid = threading.get_ident()
        _tls.js = f"{WORK}/t262-{tid}.js"
        # the blob has to live under emu's /tmp, which is <root>/tmp
        _tls.bc = f"{EMU_ROOT}/tmp/t262-{tid}.bc"
        _tls.out = f"{WORK}/t262-{tid}.out"
    return _tls.js, _tls.bc, _tls.out


def dead_reason(out, rc):
    if "cannot allocate" in out or "beyond the pool's maxsize" in out:
        return "emu pool exhausted"
    if rc < 0:
        try:
            return "killed by " + signal.Signals(-rc).name
        except ValueError:
            return "killed by signal %d" % -rc
    for line in reversed(out.splitlines()):
        if line.startswith("test: ") or "Broken:" in line or "panic:" in line:
            return line.strip()
    return "exit %d" % rc


_modlock = threading.Lock()
_moddone = {}


def module_bundle(path, opts):
    """Compile the .js files next to a module test for runtime import()."""
    d = os.path.dirname(os.path.abspath(path))
    with _modlock:
        if d in _moddone:
            return _moddone[d]
        stamp = QJSBC or os.path.join(EMU_ROOT, "dis", "jscomp.dis")
        h = hashlib.sha1((d + str(os.path.getmtime(stamp)) +
                          str(os.path.getmtime(__file__))).encode()).hexdigest()[:12]
        out = os.path.join(EMU_ROOT, "mods", h)
        try:
            os.makedirs(out, exist_ok=True)
            prelude = b""
            for hf in ("sta.js", "assert.js"):
                try:
                    with open(os.path.join(ROOT, "harness", hf), "rb") as pf:
                        prelude += pf.read() + b"\n"
                except Exception:
                    pass
            for f in sorted(os.listdir(d)):
                src = os.path.join(d, f)
                if not f.endswith(".js"):
                    if os.path.isfile(src):
                        dst0 = os.path.join(out, f)
                        try:
                            with open(src, "rb") as sf, \
                                 open(dst0, "wb") as df:
                                df.write(sf.read())
                        except Exception:
                            pass
                    continue
                rawdst = os.path.join(out, f)
                try:
                    with open(src, "rb") as sf, \
                         open(rawdst, "wb") as df:
                        df.write(sf.read())
                except Exception:
                    pass
                dst = os.path.join(out, f + ".bc")
                if os.path.exists(dst) and \
                   os.path.getmtime(dst) >= os.path.getmtime(src):
                    continue
                cs = src
                if prelude and not f.endswith("_FIXTURE.js"):
                    try:
                        staged = os.path.join(out, f + ".staged.js")
                        with open(src, "rb") as sf:
                            body = sf.read()
                        with open(staged, "wb") as df:
                            df.write(prelude + body)
                        cs = staged
                    except Exception:
                        cs = src
                try:
                    cr = compile_jsbc(cs, dst, True,
                                      opts["compile_timeout"])
                    ep = dst + ".err"
                    if cr.returncode != 0:
                        with open(ep, "w", encoding="utf-8") as ef:
                            ef.write((cr.stderr or "SyntaxError").strip())
                    elif os.path.exists(ep):
                        os.unlink(ep)
                except Exception:
                    pass
        except Exception:
            _moddone[d] = None
            return None
        _moddone[d] = h
        return h


def run_to_file(cmd, path, timeout):
    """Run cmd with output to path, killing its whole process group on timeout.

    emu can leave descendants behind if only the direct child is signalled;
    they keep burning CPU and starve the other workers.
    """
    with open(path, "wb") as of:
        p = subprocess.Popen(cmd, stdout=of, stderr=subprocess.STDOUT,
                             start_new_session=True)
        try:
            return p.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(os.getpgid(p.pid), signal.SIGKILL)
            except Exception:
                try:
                    p.kill()
                except Exception:
                    pass
            try:
                p.wait(timeout=10)
            except Exception:
                pass
            raise


def run_one(path, opts):
    """Return (category, reason, seconds). Never raises."""
    t0 = time.time()
    try:
        rel = os.path.relpath(path, ROOT)
    except Exception:
        rel = path
    try:
        raw = open(path, "rb").read()
    except Exception as e:
        return ("error", "read: %s" % e, time.time() - t0, rel)
    src = raw.decode("utf-8", "replace")
    fm = frontmatter(src)
    flags = fields(fm, "flags")
    includes = fields(fm, "includes")

    phase = etype = ""
    if has_key(fm, "negative"):
        m = re.search(
            r"negative:\s*\n\s*phase:\s*(\w+)\s*\n\s*type:\s*(\w+)", fm)
        if not m:
            return ("error", "negative without a phase", time.time() - t0, rel)
        phase, etype = m.group(1), m.group(2)

    # async tests need the runner-provided $DONE and asyncTest helpers
    async_test = "async" in flags
    # sta.js defines Test262Error, which assert.js depends on
    wanted = ["sta.js", "assert.js"]
    if async_test:
        wanted += ["doneprintHandle.js", "asyncHelpers.js"]
    wanted += [x for x in includes if x not in wanted]

    # raw tests are compiled exactly as written, with no harness prefix
    pieces = []
    if "raw" not in flags:
        # harness/ first, then the test's own directory (for _FIXTURE.js)
        seen = set()
        for inc in wanted:
            if inc in seen:
                continue
            seen.add(inc)
            hp = os.path.join(ROOT, "harness", inc)
            if not os.path.exists(hp):
                hp = os.path.join(os.path.dirname(path), inc)
            if not os.path.exists(hp):
                return ("error", "missing include: " + inc,
                        time.time() - t0, rel)
            try:
                pieces.append(open(hp, encoding="utf-8",
                                   errors="replace").read())
            except Exception as e:
                return ("error", "include %s: %s" % (inc, e),
                        time.time() - t0, rel)
    if "module" in flags and async_test:
        pieces.append(
            '\nif (typeof $DONE === "function") '
            'globalThis.$DONE = $DONE;\n')
    pieces.append(src)
    text = "\n".join(pieces)
    if "onlyStrict" in flags:
        text = '"use strict";\n' + text

    js, bc, outpath = worker_files()
    try:
        with open(js, "w", encoding="utf-8") as f:
            f.write(text)
    except Exception as e:
        return ("error", "write: %s" % e, time.time() - t0, rel)

    is_module = "module" in flags
    if is_module:
        mdir = os.path.join(WORK, "mod-%d" % threading.get_ident())
        try:
            os.makedirs(mdir, exist_ok=True)
            for f in os.listdir(os.path.dirname(path)):
                if f.endswith(".js"):
                    dst = os.path.join(mdir, f)
                    if not os.path.exists(dst):
                        with open(os.path.join(os.path.dirname(path), f), "rb") as sf, \
                             open(dst, "wb") as df:
                            df.write(sf.read())
            js = os.path.join(mdir, os.path.basename(path))
            with open(js, "wb") as mf:
                mf.write("".join(pieces).encode("utf-8", "replace"))
        except Exception as e:
            return ("error", "stage module: %s" % e, time.time() - t0, rel)

    modh = None
    if is_module or "import(" in text:
        modh = module_bundle(path, opts)
    if modh:
        # the test may import itself; the imported copy must be the staged
        # source (harness includes + test source), not the bare test file
        dst = os.path.join(EMU_ROOT, "mods", modh,
                           os.path.basename(path) + ".bc")
        try:
            cr = compile_jsbc(js, dst, True, opts["compile_timeout"])
            ep = dst + ".err"
            if cr.returncode != 0:
                with open(ep, "w", encoding="utf-8") as ef:
                    ef.write((cr.stderr or "SyntaxError").strip())
            elif os.path.exists(ep):
                os.unlink(ep)
        except Exception:
            pass

    try:
        r = compile_jsbc(js, bc, is_module, opts["compile_timeout"])
    except subprocess.TimeoutExpired:
        return ("error", "compiler timeout", time.time() - t0, rel)
    except Exception as e:
        return ("error", "compiler: %s" % e, time.time() - t0, rel)

    if phase == "parse":
        if r.returncode != 0 and (etype == "" or etype in (r.stderr or "")):
            return ("parse-pass", "", time.time() - t0, rel)
        why = "compiled cleanly" if r.returncode == 0 else \
            (r.stderr or "").strip().splitlines()[-1:] or ["?"]
        return ("parse-fail", "expected %s: %s" % (etype, why), 
                time.time() - t0, rel)

    if r.returncode != 0:
        msg = (r.stderr or "").strip().splitlines()
        # a valid test that the front end rejects is a compile failure, but
        # some suites deliberately use syntax the compiler does not know
        return ("compile-fail", msg[-1] if msg else "qjsbc exit %d" % r.returncode,
                time.time() - t0, rel)

    t1 = time.time()
    tmo = opts["timeout"]
    if opts["heavy"] > 0 and HEAVY.search(rel):
        tmo = opts["heavy"]
    # output goes to a file, not a pipe: a runaway print loop must not
    # turn into a hundred megabytes in this process
    heavy = HEAVY.search(rel) is not None
    if heavy:
        _heavy_sem.acquire()
    try:
        try:
            runargs = "/dis/jsvm.dis -q"
            if modh:
                runargs += " -m /mods/%s" % modh
            runargs += " /tmp/%s" % os.path.basename(bc)
            rc = run_to_file(
                [EMU, "-r", EMU_ROOT, "/dis/sh.dis", "-c", runargs],
                outpath, tmo)
        except subprocess.TimeoutExpired:
            return ("timeout", "> %.1fs" % tmo, time.time() - t0, rel)
        except Exception as e:
            return ("error", "emu: %s" % e, time.time() - t0, rel)
    finally:
        if heavy:
            _heavy_sem.release()

    if opts["slow"] > 0 and time.time() - t1 > opts["slow"]:
        print("SLOW %.1fs %s" % (time.time() - t1, rel), flush=True)

    try:
        sz = os.path.getsize(outpath)
        with open(outpath, "rb") as of:
            if sz > 65536:
                of.seek(sz - 65536)
            out = of.read().decode("utf-8", "replace")
    except Exception as e:
        return ("error", "output: %s" % e, time.time() - t0, rel)

    if phase == "runtime" or phase == "resolution":
        hits = [l for l in out.splitlines() if l.startswith("test: uncaught")]
        if any(("test: uncaught " + etype) in l for l in hits):
            return ("pass", "", time.time() - t0, rel)
        return ("runtime-fail", "expected %s, got %s"
                % (etype, hits[-1].strip() if hits else "no exception"),
                time.time() - t0, rel)

    if async_test:
        for line in out.splitlines():
            if line.startswith("Test262:AsyncTestFailure:"):
                return ("runtime-fail", line.strip(), time.time() - t0, rel)
    if rc != 0 or "Broken" in out or "test:" in out:
        return ("runtime-fail", dead_reason(out, rc),
                time.time() - t0, rel)
    if async_test and "Test262:AsyncTestComplete" not in out:
        return ("runtime-fail", "async test did not complete",
                time.time() - t0, rel)

    # a run that produced no VM abort can still be a pipeline failure:
    # sh errors, a missing blob, a module that would not load. Only the
    # namespace line is expected on stderr.
    noise = []
    for line in out.splitlines():
        st = line.strip()
        if st and not line.startswith("fs: fsqid:") and \
           not st.startswith("Test262:AsyncTest"):
            noise.append(st)
    if noise:
        return ("error", "pipeline: " + noise[-1], time.time() - t0, rel)
    return ("pass", "", time.time() - t0, rel)


def main():
    args = sys.argv[1:]
    global ROOT
    opts = {"timeout": 600.0, "compile_timeout": 60.0, "slow": 0.0,
            "heavy": 300.0}
    dirs = CORE_DIRS
    limit = None
    jobs = min(8, os.cpu_count() or 4)
    verbose = False
    json_path = WORK + "/run262-last.json"

    if args and not args[0].startswith("-"):
        ROOT = args.pop(0)
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--full":
            dirs = FULL_DIRS
        elif a == "--limit":
            i += 1
            limit = int(args[i])
        elif a == "--dirs":
            i += 1
            dirs = args[i].split(",")
        elif a == "--jobs":
            i += 1
            jobs = max(1, int(args[i]))
        elif a == "--timeout":
            i += 1
            opts["timeout"] = float(args[i])
        elif a == "--verbose":
            verbose = True
        elif a == "--heavy-timeout":
            i += 1
            opts["heavy"] = float(args[i])
        elif a == "--slow":
            i += 1
            opts["slow"] = float(args[i])
        elif a == "--json":
            i += 1
            json_path = args[i]
        i += 1

    if QJSBC and not os.path.exists(QJSBC):
        sys.exit("missing qjsbc; run ./build.sh")
    if not QJSBC and not os.path.exists(EMU_ROOT + "/dis/jsbc.dis"):
        sys.exit("missing jsbc.dis; run ./build.sh")
    if not os.path.exists(EMU_ROOT + "/dis/jsvm.dis"):
        sys.exit("missing jsvm.dis; run ./build.sh")

    tests = find_tests(dirs)
    # the generated stress suite is 10-20x slower than everything else; run it
    # last so ordinary progress is visible and it cannot mask a stuck worker
    tests.sort(key=lambda p: (1 if HEAVY.search(p) else 0, p))
    if limit:
        tests = tests[:limit]
    print("%d tests from %d directories, %d job(s)"
          % (len(tests), len(dirs), jobs), flush=True)

    # the generated stress suite runs as its own phase on a small fixed
    # pool with its own per-test budget, so the judged numbers never depend
    # on --jobs and a heavy timeout cannot look like a conformance failure
    heavy_tests = [p for p in tests if HEAVY.search(p)]
    normal_tests = [p for p in tests if not HEAVY.search(p)]
    t0 = time.time()

    def run_phase(phase_tests, workers, phase_opts, label):
        rows = [None] * len(phase_tests)
        done = 0
        try:
            with futures.ThreadPoolExecutor(max_workers=workers) as ex:
                futs = {ex.submit(run_one, p, phase_opts): n
                        for n, p in enumerate(phase_tests)}
                for fu in futures.as_completed(futs):
                    n = futs[fu]
                    try:
                        rows[n] = fu.result()
                    except Exception as e:  # never let a worker kill the run
                        rows[n] = ("error", "worker: %s" % e, 0.0,
                                   os.path.relpath(phase_tests[n], ROOT))
                    done += 1
                    if done % 100 == 0:
                        dt = time.time() - t0
                        rate = done / dt if dt else 0
                        print("  %s %d/%d  %.0f/s  eta %.0fs"
                              % (label, done, len(phase_tests), rate,
                                 (len(phase_tests) - done) / rate
                                 if rate else 0), flush=True)
        except KeyboardInterrupt:
            print("\ninterrupted after %d tests" % done)
        return rows

    rows = run_phase(normal_tests, jobs, opts, "exec")
    if heavy_tests:
        print("heavy phase: %d generated stress tests, %d workers, "
              "%.0fs budget each"
              % (len(heavy_tests), jobs, opts["heavy"]), flush=True)
    hopts = dict(opts)
    hopts["timeout"] = opts["heavy"]
    heavy_rows = run_phase(heavy_tests, jobs, hopts, "heavy")

    def summarize(rows_in):
        counts = Counter()
        by_reason = Counter()
        fails = []
        for row in rows_in:
            if row is None:
                continue
            cat, why, _secs, rel = row
            counts[cat] += 1
            if cat in ("pass", "parse-pass", "skip"):
                continue
            fails.append({"test": rel, "category": cat, "reason": why})
            if cat in ("parse-fail", "compile-fail"):
                by_reason["%s: %s" % (cat, why[:70])] += 1
            elif cat in ("runtime-fail", "timeout", "error"):
                by_reason["%s: %s" % (cat, why[:70])] += 1
            if verbose:
                print("%-13s %s :: %s" % (cat.upper(), rel, why), flush=True)
        return counts, by_reason, fails

    counts, by_reason, fails = summarize(rows)
    hcounts, hby_reason, hfails = summarize(heavy_rows)
    all_counts = counts.copy()
    all_counts.update(hcounts)
    fails_all = fails + hfails

    dt = time.time() - t0

    def exec_fail(c):
        return (c["runtime-fail"] + c["timeout"] + c["error"]
                + c["compile-fail"])

    print()
    print("exec  pass %d  fail %d"
          % (counts["pass"], exec_fail(counts)))
    print("heavy pass %d  fail %d   (generated stress suite, separate budget)"
          % (hcounts["pass"], exec_fail(hcounts)))
    print("judged pass %d  fail %d   (exec line; excludes heavy)"
          % (counts["pass"], exec_fail(counts)))
    print("parse pass %d  fail %d   (all)"
          % (all_counts["parse-pass"], all_counts["parse-fail"]))
    print("skip  %d  (%s)" % (all_counts["skip"], ", ".join(
        "%s %d" % (k, v) for k, v in sorted(
            Counter(r[1] for r in (rows + heavy_rows)
                    if r and r[0] == "skip").items()))))
    print("compile-fail %d  timeout %d  error %d   (all)"
          % (all_counts["compile-fail"], all_counts["timeout"],
             all_counts["error"]))
    print("            (%.1fs, %.0f tests/s)" % (dt, len(tests) / dt if dt else 0))

    if by_reason:
        print("\ntop reasons (exec):")
        for why, n in by_reason.most_common(15):
            print("  %6d  %s" % (n, why))
    if hby_reason:
        print("\ntop reasons (heavy):")
        for why, n in hby_reason.most_common(15):
            print("  %6d  %s" % (n, why))

    try:
        with open(json_path, "w") as f:
            json.dump({"root": ROOT, "dirs": dirs,
                       "counts": dict(all_counts), "failures": fails_all,
                       "judged_counts": dict(counts),
                       "judged_failures": fails,
                       "heavy_counts": dict(hcounts),
                       "heavy_failures": hfails}, f, indent=1)
        print("\nreport: %s" % json_path)
    except Exception as e:
        print("\nreport not written: %s" % e)


if __name__ == "__main__":
    main()
