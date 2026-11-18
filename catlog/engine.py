"""
CatLog's dynamic engine runs scripts inside its fake Roblox environment
(catlog.luau + harness.py) and renders observed behavior as readable Luau.
A small number of bundled static analyzers (currently Prometheus / WeAreDevs)
can produce a source reconstruction directly; completion alone is never proof
that a dump exists.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

import harness
import traceout as trace

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)
try:
    from bot.detector import best as _best_fingerprint
except ImportError:                              # standalone engine checkout
    _best_fingerprint = None


def _family_of(path):
    """Nombre de familia = carpeta de la muestra (samples/terrorlua/<familia>/x.lua)."""
    parts = os.path.normpath(os.path.abspath(path)).split(os.sep)
    return parts[-2] if len(parts) >= 2 else ""


class Job:
    """Lo minimo que harness.Runner necesita de un trabajo."""

    def __init__(self, input_path, trace_path, args):
        self.input = input_path
        self.trace_path = trace_path
        self.args = args


def static_source(name, source, allow_external=False):
    """Source from supported static analyzers (see catlog/backends).

    Only nonempty results that parse as Luau are accepted; a tool's completion
    message alone does not count as recovered source. Returns (code, reason).
    """
    low = name.lower()
    # This backend is bundled, pinned, MIT-licensed, and statically analyzes
    # input. It does not execute the protected script, so Prometheus samples can
    # use it by default without enabling arbitrary external tools.
    if low == "prometheus":
        return _node_backend(source, "prometheus_leakd", ["bin/pdeobf.js"], ["-q"])
    # Other optional third-party tools still require explicit opt-in.
    if not allow_external:
        return None, "herramientas externas desactivadas (usa --allow-external)"
    if low == "luaobfuscator":
        try:
            import luaobf
        except ImportError as e:                       # noqa: BLE001
            return None, "luaobf.py no importable: %s" % e
        return luaobf.static_source(source)
    if low in ("ironbrew2", "aztupbrew"):
        code, why = ib2_deobf(source)
        if code:
            return ("-- Devirtualizado con LuaAnalysis.Ironbrew2 (herramienta externa).\n"
                    "-- Es el programa del VM con los opcodes resueltos, NO fuente original.\n\n" + code), None
        return None, why
    return None, "sin backend estatico para " + name


def _node_backend(source, folder, argv, extra=()):
    """Run a repo-bundled Node backend (catlog/backends/<folder>) on `source`.

    Its output is accepted only if nonempty and valid Luau, as for luaobf.py.
    """
    node = shutil.which("node")
    if not node:
        return None, "node no esta instalado"
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "backends", folder)
    main = os.path.join(root, argv[0])
    if not os.path.isfile(main):
        return None, "backend ausente: " + main
    inp = tempfile.mktemp(suffix=".lua")
    out = tempfile.mktemp(suffix=".lua")
    with open(inp, "w", encoding="utf-8") as f:
        f.write(source)
    try:
        r = subprocess.run([node, main, inp, "-o", out, *extra], cwd=root,
                           capture_output=True, text=True, timeout=900)
    except subprocess.TimeoutExpired:
        return None, "el backend agoto el tiempo"
    finally:
        try:
            os.unlink(inp)
        except OSError:
            pass
    if r.returncode != 0:
        try:
            os.unlink(out)
        except OSError:
            pass
        return None, "backend termino con error: " + (r.stderr or r.stdout or "").strip()[-300:]
    if not os.path.isfile(out):
        return None, "sin salida: " + (r.stderr or r.stdout or "").strip()[-300:]
    code = open(out, encoding="utf-8", errors="replace").read()
    os.unlink(out)
    if not code.strip() or not _parses_luau(code):
        return None, "la salida del backend no compila como Luau"
    return code, None


def ib2_deobf(source):
    """Devirtualiza IronBrew2 con LuaAnalysis.Ironbrew2 (herramienta externa).

    Es un binario .NET en /home/user/tools/ib2deobf. Devuelve el programa del VM
    devirtualizado (legible, con el switch de opcodes resuelto), no fuente
    original: la estructura del interprete sigue ahi, sin los handlers.
    """
    root = os.environ.get("IB2_DIR", "/home/user/tools/ib2deobf")
    dotnet = os.environ.get("DOTNET_BIN", "/home/user/.dotnet/dotnet")
    dll = os.path.join(root, "LuaAnalysis.Ironbrew2.dll")
    if not (os.path.isfile(dll) and os.path.isfile(dotnet)):
        return None, "LuaAnalysis.Ironbrew2 o dotnet no disponibles"
    inp = tempfile.mktemp(suffix=".lua")
    out = os.path.join(root, "output.lua")
    with open(inp, "w", encoding="utf-8") as f:
        f.write(source)
    try:
        subprocess.run([dotnet, dll, inp], cwd=root, capture_output=True,
                       text=True, timeout=900)
    except subprocess.TimeoutExpired:
        return None, "el devirtualizador agoto el tiempo"
    finally:
        try:
            os.unlink(inp)
        except OSError:
            pass
    if not os.path.isfile(out):
        return None, "no escribio output.lua (probablemente no es IronBrew2)"
    code = open(out, encoding="utf-8", errors="replace").read()
    try:
        os.unlink(out)
    except OSError:
        pass
    if not code.strip() or not _parses_luau(code):
        return None, "la salida del devirtualizador no compila"
    return code, None


def _parses_luau(code):
    comp = os.path.join(os.environ.get("LUAU_BIN", "/home/user/.luau-bin"), "luau-compile")
    if not os.path.isfile(comp):
        return True
    path = tempfile.mktemp(suffix=".luau")
    with open(path, "w", encoding="utf-8") as f:
        f.write(code)
    try:
        r = subprocess.run([comp, path], capture_output=True, timeout=180)
        return b"SyntaxError" not in (r.stdout + r.stderr)
    finally:
        os.unlink(path)


def _deobfuscate(input_path, source, out_path, args):
    """Ejecuta `source` en el mock y escribe la traza legible en `out_path`."""
    # 1) si hay backend estatico probado, manda el: es fuente, no traza
    name = getattr(args, "obfuscator", None)
    if not name and _best_fingerprint:
        hit, _hits = _best_fingerprint(source)
        if hit and hit.obfuscator == "prometheus":
            name = hit.obfuscator
    name = name or _family_of(input_path)
    code, why = static_source(name, source, getattr(args, "allow_external", False))
    if code:
        with open(out_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(code)
        print("[*] fuente estatica (%s): %d bytes" % (name, len(code)))
        print("[+] result: " + out_path)
        return out_path
    if getattr(args, "allow_external", False) and name.lower() in ("luaobfuscator", "prometheus", "ironbrew2"):
        print("[!] herramienta externa no disponible:", why, file=sys.stderr)
    workdir = tempfile.mkdtemp(prefix="deobf_")
    trace_path = os.path.join(workdir, os.path.basename(input_path) + ".deobf.luau")
    cache_path = harness.load_p2d_cache(input_path, getattr(args, "studio", False))
    job = Job(input_path, trace_path, args)
    runner = harness.Runner(job)
    cfg = harness.user_cfg(args, harness.base_cfg(args))
    body, err = runner.run(source, cfg)
    # Un loader grande casi nunca lleva el payload dentro: se lo pide por HTTP a
    # un pastebin (MoonSec). Si el run pidio URLs y no hay cache, se descargan y
    # se repite UNA vez. Sin --http se comporta como siempre (respuesta de relleno).
    if getattr(args, "http", False) and body is not None:
        urls = harness.pending_urls(harness.LAST_RAW[0])
        missing = [u for u in urls if u not in harness.HTTP_CACHE]
        if missing:
            harness.fetch_urls(missing)
            body, err = runner.run(source, cfg)
    if body is None:
        harness.save_raw(args.raw)
        runner.finish()
        # No complete ENVLOG-BEGIN/END block means the trace logger failed (or
        # timed out before it could close one). Return a short, valid Lua
        # comment rather than leaking harness stdout/stderr into the dump.
        with open(out_path, "w", encoding="utf-8", newline="\n") as f:
            f.write("-- [ERROR] Stopped due to: Environment logger did not return a complete trace.\n")
        print("[*] Stopped due to environment logger error", file=sys.stderr)
        return out_path
    runner.finish()
    harness.save_raw(args.raw)
    body = harness.take_p2d(body, cache_path, args.studio)
    body = harness.p2d_miss(body, cache_path)
    chunks, body = harness.take_chunks(body)
    parts, rec_summary, body = harness.take_recover(body)
    body, strings = trace.take_strings(body)
    artifacts = harness.write_artifacts(parts, chunks, out_path, getattr(args, "chunks", None))
    # A completed run is not automatically a dump. In particular, VM-only
    # scripts can finish without exposing any statement or source payload; do
    # not ship the CatLog banner as if it were recovered program code.
    if trace.stmt_count(body) == 0:
        with open(out_path, "w", encoding="utf-8", newline="\n") as f:
            f.write("")
        print("[*] no executable script code was observed; no dump produced", file=sys.stderr)
        shutil.rmtree(workdir, ignore_errors=True)
        return out_path
    body = trace.recover_note(body, rec_summary, len(artifacts)) or body
    text = trace.render(trace.header(input_path) + body, args, preamble=False)
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    if strings is not None:
        with open(re.sub(r"(\.[^.]+)$", ".strings.txt", out_path), "w", encoding="utf-8") as f:
            f.write(strings)
    trace.status_line(body)
    shutil.rmtree(workdir, ignore_errors=True)
    return out_path


HOST_MARKERS = ("No such file or directory", "Permission denied", "Exec format error",
                "is not available on this host", "Errno")


def _host_problem(exc: BaseException) -> bool:
    """A deployment problem is not a problem with the user's script."""
    if isinstance(exc, (FileNotFoundError, PermissionError, SystemExit)):
        return True
    return any(marker in str(exc) for marker in HOST_MARKERS)


def deobfuscate(input_path, source, out_path, args):
    """Never let a host problem reach the log as a traceback.

    A missing or non-executable Luau binary used to surface as a subprocess
    traceback full of absolute paths. Those paths are somebody's home directory
    and none of a Discord user's business. Everything host-shaped is caught here
    and turned into one sentence, without paths.
    """
    try:
        return _deobfuscate(input_path, source, out_path, args)
    except (Exception, SystemExit) as exc:          # noqa: BLE001
        if not _host_problem(exc):
            raise
        detail = str(exc) if isinstance(exc, SystemExit) else type(exc).__name__
        if not detail or "Traceback" in detail:
            detail = "the engine could not start"
        print("[!] " + detail, file=sys.stderr)
        sys.exit(2)
