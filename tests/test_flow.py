"""End-to-end test of `.l` without Discord: a fake context drives the real command.

This is the test that would have caught the closed-file bug: it builds the
files the command would upload and reads them back.
"""
from __future__ import annotations

import asyncio
import io
import sys
import zipfile
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "catlog"))

SAMPLE = ROOT / "tests" / "fixtures" / "sample_obfuscated.lua"
if not SAMPLE.is_file():                     # keep the suite runnable without the fixture
    SAMPLE = ROOT / "tests" / "fixtures" / "_generated.lua"
    SAMPLE.write_text(
        'local a,b,c = 1,2,3\n'
        'local function f(x) return x * 2 end\n'
        'print(f(a + b + c))\n')


class FakeMessage:
    def __init__(self, filename: str, data: bytes, content: str = "") -> None:
        self.attachments = [SimpleNamespace(filename=filename, size=len(data),
                                            read=self._read(data))]
        self.reference = None
        self.content = content

    @staticmethod
    def _read(data: bytes):
        async def read() -> bytes:
            return data
        return read


class FakeReply:
    def __init__(self, ctx: "FakeCtx", index: int) -> None:
        self.ctx = ctx
        self.index = index
        self.edits: list[object] = []
        self.deleted = False

    async def edit(self, **kwargs) -> None:
        self.edits.append(kwargs)
        self.ctx.replies[self.index].update(kwargs)

    async def delete(self) -> None:
        self.deleted = True
        self.ctx.replies[self.index]["deleted"] = True


class FakeCtx:
    def __init__(self, message: FakeMessage) -> None:
        self.message = message
        self.author = SimpleNamespace(id=1)
        self.replies: list[dict] = []

    async def reply(self, **kwargs):
        self.replies.append(kwargs)
        return FakeReply(self, len(self.replies) - 1)

    async def send(self, **kwargs):
        self.replies.append(kwargs)


def run_command(name: str, ctx: FakeCtx) -> None:
    from bot import main as botmain
    from bot.config import Config

    bot = botmain.CatLogBot(Config.from_env())
    botmain.register(bot)
    command = bot.get_command(name)
    assert command is not None, name
    asyncio.run(command.callback(ctx))


def read_upload(upload) -> bytes:
    """Read a discord.File back, exactly what the upload would send."""
    fp = upload.fp
    fp.seek(0)
    return fp.read()


def test_lua_attachment_returns_one_result() -> None:
    data = SAMPLE.read_bytes()
    ctx = FakeCtx(FakeMessage("sample.lua", data))
    run_command("l", ctx)

    files = [r["files"] for r in ctx.replies if "files" in r]
    assert files, "no file was uploaded"
    names = [f.filename for f in files[0]]
    assert names == ["catlog_result.lua"], names
    payload = read_upload(files[0][0])
    text = payload.decode("utf-8")
    assert text.splitlines()[0] == "-- Logged with Catmio | https://discord.gg/2aDSEyhcq"
    comment_lines = [line for line in text.splitlines() if line.lstrip().startswith("--")]
    assert len(comment_lines) == 1, comment_lines
    final_message = ctx.replies[-1]
    expected_preview = "```lua\n" + "\n".join(text.splitlines()[:3]) + "\n```"
    assert final_message["content"] == expected_preview
    assert "CatLog finished" not in str(final_message)
    assert ctx.replies[0].get("deleted") is True


def test_zip_returns_result_plus_its_files() -> None:
    script = SAMPLE.read_text(errors="replace")
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("../../escape.lua", 'print("should be refused")')
        z.writestr("pkg/init.lua", script)
        z.writestr("pkg/config.lua", 'return { name = "demo" }')
        z.writestr("pkg/notes.md", "# not a script")
    ctx = FakeCtx(FakeMessage("pack.zip", buf.getvalue()))
    run_command("l", ctx)

    files = [r["files"] for r in ctx.replies if "files" in r][0]
    names = [f.filename for f in files]
    assert names[0] == "catlog_result.lua", names
    assert "config.lua" in names, names
    assert all(".." not in n for n in names), names
    assert all(len(read_upload(f)) > 0 for f in files), "an uploaded file was empty"
    config = read_upload(files[names.index("config.lua")]).decode()
    assert config.strip() == 'return { name = "demo" }', "zip file was altered"


def test_zip_without_a_script_is_refused_kindly() -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("photo.png", b"\x89PNG")
    ctx = FakeCtx(FakeMessage("images.zip", buf.getvalue()))
    run_command("l", ctx)
    assert not any("files" in r for r in ctx.replies)
    embed = ctx.replies[0]["embed"]
    assert "no script" in embed.title.lower(), embed.title


def test_no_attachment_points_at_help() -> None:
    ctx = FakeCtx(FakeMessage("nothing", b""))
    ctx.message.attachments = []
    run_command("l", ctx)
    assert not any("files" in r for r in ctx.replies)
    assert ".l" in ctx.replies[0]["embed"].description


def test_detect_on_a_zip_reads_inside_it() -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("pkg/init.lua", SAMPLE.read_text(errors="replace"))
    ctx = FakeCtx(FakeMessage("pack.zip", buf.getvalue()))
    run_command("detect", ctx)
    embed = ctx.replies[0]["embed"]
    family = embed.fields[0].value  # "Obfuscator"
    assert family and family != "unknown", f"family not identified: {family}"


def needs_engine(fn):
    """Skip a case when this host has no working engine instead of failing."""
    def wrapper():
        from bot.runner import engine_available
        if not engine_available():
            print(f"skip {fn.__name__}: no luau built for this host "
                  f"(scripts/build_luau.sh)")
            return
        fn()
    wrapper.__name__ = fn.__name__
    return wrapper


for _name, _fn in list(globals().items()):
    if _name.startswith("test_") and callable(_fn) and _name != "test_no_attachment_points_at_help":
        globals()[_name] = needs_engine(_fn)


if __name__ == "__main__":
    failures = 0
    for name, fn in sorted(globals().items()):
        if name.startswith("test_") and callable(fn):
            try:
                fn()
                print(f"ok   {name}")
            except Exception as exc:                    # noqa: BLE001
                failures += 1
                print(f"FAIL {name}: {type(exc).__name__}: {exc}")
    print(f"\n{'all good' if not failures else f'{failures} failing'}")
    sys.exit(1 if failures else 0)
