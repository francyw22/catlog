import aiohttp
import asyncio
import logging
import io
import os
import re
import sqlite3
import subprocess
import sys
import time
import pathlib
from datetime import datetime

import aiohttp
import discord

import router
from bot.code import extract_code, FENCE, INLINE
from catlog.output import brand_lua, format_trace, prepare_output, random_name, failure_message, payload_has_code
from catlog.file_policy import protected_name, protected_url
from catlog.channel_policy import channel_ids
from catlog import daylimit

# ------------------------------------------------------------------ config from .env
LOG = logging.getLogger("catlog.legacy_bot")
ROOT = pathlib.Path(__file__).resolve().parent
ENV  = ROOT / ".env"

def _env(key: str, default: str = "") -> str:
    if ENV.is_file():
        for line in ENV.read_text().splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                k, _, v = line.partition("=")
                if k.strip() == key:
                    return v.strip()
    return os.environ.get(key, default)

TOKEN      = _env("DISCORD_TOKEN", "ur bot token")
# Configure the channel explicitly in .env; do not embed a real channel ID in source.
CHANNEL_ID = int(_env("CHANNEL_ID", "0") or "0")
try:
    CHANNEL_IDS = channel_ids("", _env("CHANNEL_IDS", ""))
except ValueError as exc:
    raise SystemExit(str(exc)) from exc
PREFIX     = _env("PREFIX", ".l")
TIMEOUT    = int(_env("TIMEOUT", "300"))
SUPPORT_URL = _env("SUPPORT_SERVER", "https://discord.gg/2aDSEyhcq").strip() or "https://discord.gg/2aDSEyhcq"
MAX_DL     = int(_env("MAX_DL", str(8 * 1024 * 1024)))

_default_lute = "lute.exe" if sys.platform == "win32" else "lute"
LUTE = ROOT / _env("HOOKOP_BIN", _default_lute)
TMP  = ROOT / "bot_tmp"
TMP.mkdir(exist_ok=True)

ACCENT  = 0x5865F2
GOOD    = 0x57F287
BAD     = 0xED4245
WARN    = 0xFEE75C

URL_RE  = re.compile(r"https?://[^\s<>()]+", re.I)
OK_EXT  = (".lua", ".luau", ".txt")

ENGINE_LABEL = {"envlog": "env logger", "prom": "prometheus"}

# .l uses the execution tracer; .d prompts and .prom forces Prometheus.
CMD_ENGINE = {PREFIX: "envlog", ".prom": "prom"}

# many script hosts 403 the default aiohttp UA — look like a browser
UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
      "AppleWebKit/537.36 (KHTML, like Gecko) "
      "Chrome/124.0 Safari/537.36")

def _raw_url(url: str) -> str:
    """Turn common share links into their raw/plaintext form."""
    # github.com/u/r/blob/... -> raw.githubusercontent.com/u/r/...
    m = re.match(r"https?://github\.com/([^/]+/[^/]+)/blob/(.+)", url, re.I)
    if m:
        return f"https://raw.githubusercontent.com/{m.group(1)}/{m.group(2)}"
    # pastebin.com/xxxx -> pastebin.com/raw/xxxx
    m = re.match(r"https?://pastebin\.com/(?!raw/)([A-Za-z0-9]+)$", url, re.I)
    if m:
        return f"https://pastebin.com/raw/{m.group(1)}"
    # pastes.dev/xxxx -> api.pastes.dev/xxxx (the site is an SPA)
    m = re.match(r"https?://pastes\.dev/([A-Za-z0-9]+)$", url, re.I)
    if m:
        return f"https://api.pastes.dev/{m.group(1)}"
    return url

# ------------------------------------------------------------------ engine
def _dump_blocking(in_path: pathlib.Path, out_path: pathlib.Path, engine=None):
    """Route to the right engine. Returns (ok, reason, took, engine)."""
    return router.run(in_path, out_path, engine=engine,
                      timeout=TIMEOUT, lute_bin=LUTE,
                      stellar_post=_env("CATMIO_STELLAR_POST", "0") == "1")

# ------------------------------------------------------------------ bot
intents = discord.Intents.default()
intents.message_content = True
bot = discord.Client(intents=intents)
queue: "asyncio.Queue[dict]" = asyncio.Queue()
http: aiohttp.ClientSession | None = None


async def react(msg, emoji):
    try: await msg.add_reaction(emoji)
    except discord.HTTPException: pass

async def unreact(msg, emoji):
    try: await msg.remove_reaction(emoji, bot.user)
    except discord.HTTPException: pass


async def safe_reply(msg, *args, **kwargs):
    """Reply, falling back to a plain channel send if the message was deleted."""
    mention_author = kwargs.pop("mention_author", False)
    try:
        return await msg.reply(*args, mention_author=mention_author, **kwargs)
    except discord.HTTPException as ex:
        if ex.code not in (50035, 10008):
            raise
    for f in kwargs.get("files", []) or ([kwargs["file"]] if kwargs.get("file") else []):
        try: f.reset()
        except Exception: pass
    return await msg.channel.send(*args, **kwargs)


async def gather_jobs(message) -> list[dict]:
    """Pull every dumpable script out of a message (and the one it replies to)."""
    sources = [message]
    if message.reference and message.reference.resolved:
        sources.append(message.reference.resolved)

    jobs, seen = [], set()
    for src in sources:
        for att in getattr(src, "attachments", []):
            if not protected_name(att.filename) and att.filename.lower().endswith(OK_EXT) and att.id not in seen:
                seen.add(att.id)
                jobs.append({"name": att.filename, "att": att, "url": None})

        text = getattr(src, "content", "") or ""
        # Accept pasted Discord code blocks (including blocks in a reply).
        # The URL search must not treat URLs *inside* a script as more jobs.
        code = extract_code(text, ".")
        if code and len(code.encode("utf-8")) <= MAX_DL:
            key = ("code", code)
            if key not in seen:
                seen.add(key)
                jobs.append({"name": "pasted.lua", "att": None, "url": None, "code": code})
        outside_code = INLINE.sub("", FENCE.sub("", text))
        for url in URL_RE.findall(outside_code):
            url = url.rstrip(".,)`'\"")
            if url in CMD_ENGINE or url in seen or protected_url(url):
                continue
            seen.add(url)
            name = url.split("?")[0].rstrip("/").split("/")[-1] or "script"
            if not name.lower().endswith(OK_EXT):
                name += ".lua"
            jobs.append({"name": name, "att": None, "url": url})
    return jobs


async def fetch_source(job) -> str:
    if job.get("code") is not None:
        return job["code"]
    if job["att"] is not None:
        return (await job["att"].read()).decode("utf-8", "surrogateescape")
    url = _raw_url(job["url"])
    if protected_url(url):
        raise ValueError("protected filename")
    headers = {"User-Agent": UA, "Accept": "*/*"}
    async with http.get(url, headers=headers,
                        timeout=aiohttp.ClientTimeout(total=30)) as r:
        r.raise_for_status()
        if protected_url(str(r.url)):
            raise ValueError("protected filename")
        ctype = r.headers.get("Content-Type", "").lower()
        if "text/html" in ctype:
            raise ValueError("got an HTML page, not a raw script — use a raw link")
        chunks, total = [], 0
        async for part in r.content.iter_chunked(65536):
            total += len(part)
            if total > MAX_DL:
                raise ValueError("file too large")
            chunks.append(part)
        body = b"".join(chunks).decode("utf-8", "surrogateescape")
        if body.lstrip()[:1] == "<":
            raise ValueError("got an HTML page, not a raw script — use a raw link")
        return body


async def worker():
    await bot.wait_until_ready()
    while True:
        job = await queue.get()
        message, name = job["message"], job["name"]
        stamp = f"{int(time.time()*1000)}_{os.getpid()}"
        in_rel  = f"bot_tmp/{stamp}.lua"
        out_rel = f"bot_tmp/{stamp}_out.lua"
        in_path, out_path = ROOT / in_rel, ROOT / out_rel

        # Discord reaction round-trips must not delay the actual engine.
        async def mark_running():
            try:
                await unreact(message, "🕓")
                await react(message, "⏳")
            except Exception as exc:
                LOG.debug("Could not update job reaction: %s", type(exc).__name__)
        status_task = asyncio.create_task(mark_running())
        try:
            src = await fetch_source(job)
            in_path.write_text(src, encoding="utf-8", errors="surrogateescape")

            ok, reason, took, used = await asyncio.to_thread(
                _dump_blocking, in_path, out_path, job.get("engine"))

            # All dump engines and input types use the same result format.
            if (out_path.is_file() and out_path.stat().st_size > 0
                    and (used != "envlog" or payload_has_code(out_path.read_bytes()))):
                raw = out_path.read_bytes()
                data = await asyncio.to_thread(
                    prepare_output, raw, reason if not ok else ""
                ) if used == "envlog" else brand_lua(await asyncio.to_thread(format_trace, raw))
                out_name = random_name("result.lua")
                lines = len(data.splitlines())
                label = ENGINE_LABEL.get(used, str(used or "engine"))
                if ok:
                    content = (f"**`{out_name}`**\n\n"
                               f"`{label}` · `{lines:,} lines` · "
                               f"`{len(data)/1024:.1f} KB` · `{took:.2f}s`")
                else:
                    failure_text = failure_message(reason)
                    content = f"**`{out_name}`**\n\n{failure_text}"
                with io.BytesIO(data) as fh:
                    await safe_reply(message, content=content,
                                     file=discord.File(fh, filename=out_name))
                await unreact(message, "⏳")
            else:
                # There is nothing to attach: do not claim an output exists.
                label = f"skipped — took over {TIMEOUT}s" if reason == "timeout" else (reason or "no output was produced")
                e = discord.Embed(color=WARN if reason == "timeout" else BAD,
                                  timestamp=datetime.now())
                e.description = f"**`{name}`**\n{label}"
                e.set_footer(text="Catmio")
                await safe_reply(message, embed=e)
                await unreact(message, "⏳")
                await react(message, "⏱️" if reason == "timeout" else "❌")

        except Exception as ex:
            LOG.warning("Job processing failed (%s)", type(ex).__name__)
            e = discord.Embed(color=BAD, timestamp=datetime.now())
            e.description = f"**`{name}`**\ncouldn't read or process that — check the bot logs."
            e.set_footer(text="Catmio")
            try:
                await safe_reply(message, content=message.author.mention, embed=e,
                                 mention_author=True)
            except discord.HTTPException:
                pass
            await unreact(message, "⏳")
            await react(message, "❌")
        finally:
            if not status_task.done():
                status_task.cancel()
            for p in (in_path, out_path):
                try: p.unlink()
                except OSError: pass
            queue.task_done()


@bot.event
async def on_ready():
    global http
    if http is None:
        http = aiohttp.ClientSession()
    bot.loop.create_task(worker())
    await bot.change_presence(activity=discord.Activity(
        type=discord.ActivityType.watching, name=f"{PREFIX} · dumps"))
    print(f"online as {bot.user} · channels {sorted({CHANNEL_ID, *CHANNEL_IDS} - {0})}")


async def enqueue(message, jobs, engine):
    """Queue jobs against a given engine (None = auto-detect)."""
    try:
        allowed = daylimit.reserve(message.author.id, len(jobs))
    except (sqlite3.Error, OSError):
        LOG.exception("daily limit storage failed")
        await safe_reply(message, daylimit.ERROR_MESSAGE)
        return
    if not allowed:
        await safe_reply(message, daylimit.LIMIT_MESSAGE)
        return
    pos = queue.qsize()
    for j in jobs:
        j["message"] = message
        j["engine"] = engine
        await queue.put(j)
    await react(message, "🕓")
    if pos or len(jobs) > 1:
        note = f"queued `{len(jobs)}` · `{pos}` ahead" if pos else f"queued `{len(jobs)}`"
        try:
            await safe_reply(message, note, delete_after=6)
        except discord.HTTPException:
            pass


class EnginePicker(discord.ui.View):
    """Buttons shown by .d so the user picks the engine themselves."""

    def __init__(self, message, jobs):
        super().__init__(timeout=60)
        self.message = message
        self.jobs = jobs
        self.prompt = None

    async def interaction_check(self, interaction) -> bool:
        if interaction.user.id != self.message.author.id:
            await interaction.response.send_message(
                "that's not your script.", ephemeral=True)
            return False
        return True

    async def on_timeout(self):
        if self.prompt:
            try:
                await self.prompt.delete()
            except discord.HTTPException:
                pass

    async def _pick(self, interaction, engine):
        for child in self.children:
            child.disabled = True
        self.stop()

        label = "auto-detect" if engine is None else ENGINE_LABEL[engine]
        e = discord.Embed(color=ACCENT, description=f"running **{label}**...")
        e.set_footer(text="Catmio")
        try:
            await interaction.response.edit_message(embed=e, view=None)
        except discord.HTTPException:
            pass

        await enqueue(self.message, self.jobs, engine)

    @discord.ui.button(label="auto-detect", style=discord.ButtonStyle.primary)
    async def auto(self, interaction, button):
        await self._pick(interaction, None)

    @discord.ui.button(label="prometheus", style=discord.ButtonStyle.secondary)
    async def prom(self, interaction, button):
        await self._pick(interaction, "prom")

    @discord.ui.button(label="env logger", style=discord.ButtonStyle.secondary)
    async def envlog(self, interaction, button):
        await self._pick(interaction, "envlog")


@bot.event
async def on_message(message):
    if message.author.bot or (message.channel.id != CHANNEL_ID and message.channel.id not in CHANNEL_IDS):
        return

    content = message.content.strip()

    cmd = content.split(None, 1)[0].lower() if content else ""
    if cmd == ".daylimit":
        argument = content.split(None, 1)[1] if len(content.split(None, 1)) > 1 else ""
        try:
            result = daylimit.set_enabled(message.author.id, argument)
        except (sqlite3.Error, OSError):
            LOG.exception("daily limit storage failed")
            result = daylimit.ERROR_MESSAGE
        await safe_reply(message, result)
        return

    # -- help and support --
    if content == ".help":
        e = discord.Embed(title="Catmio · Help", color=ACCENT,
                          description=f"`{PREFIX}`\n`.d`\n`.prom`\n`.help`")
        e.add_field(name=".support", value="Get the Catmio server invite.", inline=False)
        e.set_footer(text="Catmio")
        await safe_reply(message, embed=e)
        return

    if content == ".support":
        await safe_reply(message, f"Catmio support: {SUPPORT_URL}")
        return

    # -- .cfg command --
    if content == ".cfg":
        e = discord.Embed(color=ACCENT, timestamp=datetime.now())
        e.title = "Env Logger Settings"
        e.description = (
            "**General**\n"
            "`output` → `out.lua`\n"
            "`debug` → `false`\n"
            "`prod` → `false`\n\n"
            "**Features**\n"
            "`hookOp` → `true`\n"
            "`explore_funcs` → `true`\n"
            "`minifier` → `true`\n"
            "`inf_loops` → `true`\n"
            "`discord` → `true`\n"
            "`constants` → `false`\n"
            "`type_annotations` → `false`\n\n"
            "**Limits**\n"
            "`while_limit` → `1,500,000`\n\n"
            "Pass settings as extra args: `.l script.lua debug hookOp=false`"
        )
        e.set_footer(text="Catmio")
        await safe_reply(message, embed=e)
        return

    cmd = content.split(None, 1)[0].lower() if content else ""

    # -- .d command: pick the engine from a menu --
    if cmd == ".d":
        jobs = await gather_jobs(message)
        if not jobs:
            e = discord.Embed(color=ACCENT, description=(
                "attach a `.lua`/`.luau`/`.txt`, paste a code block, drop a raw link, or reply with `.d`."
            ))
            e.set_footer(text="Catmio")
            await safe_reply(message, embed=e)
            return

        names = ", ".join(f"`{j['name']}`" for j in jobs[:3])
        if len(jobs) > 3:
            names += f" +{len(jobs) - 3} more"
        e = discord.Embed(color=ACCENT, timestamp=datetime.now())
        e.title = "pick a deobfuscator"
        e.description = f"{names}\n\nchoose which engine to run:"
        e.set_footer(text="Catmio · only you can pick · times out in 60s")

        view = EnginePicker(message, jobs)
        view.prompt = await safe_reply(message, embed=e, view=view)
        return

    if cmd == ".envlog" or cmd not in CMD_ENGINE:
        return
    engine = CMD_ENGINE[cmd]

    jobs = await gather_jobs(message)
    if not jobs:
        e = discord.Embed(color=ACCENT, description=(
            f"attach a `.lua`/`.luau`/`.txt`, paste a code block, drop a raw link, or reply with `{cmd}`."
        ))
        e.set_footer(text="Catmio")
        await safe_reply(message, embed=e)
        return

    await enqueue(message, jobs, engine)


BANNER = "\n  CATMIO\n  Script tracing and deobfuscation\n"


def run_bot_forever():
    """Run the bot, restarting it if it crashes."""
    import traceback
    while True:
        print(f"[{datetime.now():%H:%M:%S}] starting bot...")
        try:
            bot.run(TOKEN)
        except KeyboardInterrupt:
            print("\nstopped.")
            return
        except Exception:
            traceback.print_exc()
        print(f"[{datetime.now():%H:%M:%S}] bot stopped, restarting in 5s...")
        try:
            time.sleep(5)
        except KeyboardInterrupt:
            print("\nstopped.")
            return


def cli_dump():
    inp = input(" input file (.lua): ").strip().strip('"')
    if not inp:
        print("no input file.")
        return
    in_path = pathlib.Path(inp).resolve()
    if not in_path.is_file():
        print(f"no such file: {in_path}")
        return

    out = input(" output file [out.lua]: ").strip().strip('"') or "out.lua"
    out_path = pathlib.Path(out).resolve()

    eng = input(" force engine (prom/envlog, blank = auto): ").strip().lower()
    engine = eng if eng in ("prom", "envlog") else None

    print("\nprocessing...")
    ok, reason, took, used = router.run(in_path, out_path, engine=engine,
                                        timeout=TIMEOUT, lute_bin=LUTE)
    if ok:
        print(f"[{used}] done in {took:.2f}s -> {out_path}")
    else:
        print(f"[{used}] failed after {took:.2f}s: {reason}")


def cli_obfuscate():
    inp = input(" input file (.lua): ").strip().strip('"')
    if not inp:
        print("no input file.")
        return
    in_path = pathlib.Path(inp).resolve()
    if not in_path.is_file():
        print(f"no such file: {in_path}")
        return

    preset = input(" preset (weak/medium/strong/encrypt/yap) [medium]: ").strip() or "medium"
    subprocess.run(["node", "obf.js", preset, str(in_path)],
                   cwd=str(ROOT / "v1sexy"))


def menu():
    while True:
        print(BANNER)
        print("  [1] dump a script (auto-detects engine)")
        print("  [2] run discord bot (auto-restart on crash)")
        print("  [3] obfuscate a script (prometheus)")
        print("  [4] exit\n")
        try:
            choice = input(" select option [1-4]: ").strip()
        except (EOFError, KeyboardInterrupt):
            return

        print()
        if choice == "1":
            cli_dump()
        elif choice == "2":
            run_bot_forever()
            return
        elif choice == "3":
            cli_obfuscate()
        elif choice == "4":
            return
        else:
            print("invalid option.")

        input("\n press enter to continue...")


if __name__ == "__main__":
    # `python bot.py bot` skips the menu (used by Docker).
    if len(sys.argv) > 1 and sys.argv[1] == "bot":
        bot.run(TOKEN)
    else:
        menu()