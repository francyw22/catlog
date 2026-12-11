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
from bot.timing import DeliveryTimer
from bot.code import extract_code, plain_code, FENCE, INLINE
from bot.fetch import fetch as safe_fetch, find_urls, script_body_error
from catlog.output import brand_lua, format_trace, prepare_output, random_name, payload_has_code
from catlog.file_policy import protected_name, protected_url
from catlog.channel_policy import channel_ids
from catlog import daylimit
from catlog.delivery import prepare_delivery
from catlog.safe_io import read_regular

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

ENGINE_LABEL = {"envlog": "env logger", "prom": "prometheus", "orvyn": "orvyn devirtualizer", "volt": "voltfuscator unpacker"}

# .l uses the execution tracer; .d prompts and .prom forces Prometheus.
CMD_ENGINE = {PREFIX: None, ".prom": "prom"}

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
queue: "asyncio.Queue[dict]" = asyncio.Queue(maxsize=128)
worker_task: asyncio.Task | None = None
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
        outside_code = "" if code and plain_code(text) else INLINE.sub("", FENCE.sub("", text))
        for url in find_urls(outside_code):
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
        attachment = job["att"]
        if getattr(attachment, 'size', 0) > MAX_DL:
            raise ValueError('file too large')
        data = await attachment.read()
        if len(data) > MAX_DL:
            raise ValueError('file too large')
        return data.decode('utf-8', 'surrogateescape')
    result = await safe_fetch(_raw_url(job['url']), max_bytes=MAX_DL, timeout=30)
    if not result.ok or result.data is None:
        raise ValueError(result.error or 'download failed')
    error = script_body_error(result.data)
    if error:
        raise ValueError(error)
    return result.data.decode('utf-8', 'surrogateescape')


async def worker():
    await bot.wait_until_ready()
    pending_send = None

    async def deliver(message, data, timer=None):
        delivered = False
        try:
            files = [discord.File(io.BytesIO(data), filename=random_name("result.lua"))]
            if timer is None or not await timer.attach(files):
                await safe_reply(message, content=None, files=files)
            delivered = True
        except Exception as exc:
            # Never send a second result on upload failure: Discord may have
            # accepted the first request even when its response was lost.
            LOG.warning("Result upload failed (%s)", type(exc).__name__)
        finally:
            if timer is not None:
                timer.finish_one(delivered)
            queue.task_done()

    try:
        while True:
            job = await queue.get()
            message, name = job["message"], job["name"]
            timer = job.get("timer")
            if timer is not None:
                timer.activate()
            stamp = f"{time.time_ns()}_{os.getpid()}"
            in_rel = f"bot_tmp/{stamp}.lua"
            out_rel = f"bot_tmp/{stamp}_out.lua"
            in_path, out_path = ROOT / in_rel, ROOT / out_rel
            handed_off = False
            try:
                try:
                    step = "input"
                    src = await fetch_source(job)
                    step = "workspace"
                    in_path.write_text(src, encoding="utf-8", errors="surrogateescape")
                    step = "engine"
                    ok, reason, took, used = await asyncio.to_thread(
                        _dump_blocking, in_path, out_path, job.get("engine"))
                    step = "output"
                    raw = await asyncio.to_thread(read_regular, out_path, 8 * 1024 * 1024)
                    if raw is None:
                        raw = b''
                        ok, reason = False, "output exceeds the configured limit or is not a regular file"
                    step = "preparation"
                    data = await asyncio.to_thread(prepare_delivery, raw, reason or "",
                                                   ok=ok, engine=used)
                except Exception as exc:
                    LOG.warning("[CATLOG-JOB] failed step=%s error_type=%s", step, type(exc).__name__)
                    reason = {
                        "input": "input could not be read or downloaded",
                        "workspace": "job workspace could not be written",
                        "engine": "job processing failed before an engine result was available",
                        "output": "job output could not be read",
                        "preparation": "result preparation failed",
                    }.get(step, "job processing failed before an engine result was available")
                    data = prepare_delivery(None, reason, ok=False)
                # Overlap the NEXT job's processing with this job's upload.
                # One pending upload plus one computed result bounds memory;
                # native engines remain strictly serial on limited hosting.
                if pending_send is not None:
                    await pending_send
                pending_send = asyncio.create_task(deliver(message, data, timer))
                handed_off = True
            finally:
                if not handed_off:
                    if timer is not None:
                        timer.finish_one(False)
                    queue.task_done()
                for p in (in_path, out_path, out_path.with_suffix(".artifacts.zip")):
                    try: p.unlink()
                    except OSError: pass
    finally:
        if pending_send is not None:
            if asyncio.current_task().cancelling():
                pending_send.cancel()
            await asyncio.gather(pending_send, return_exceptions=True)


@bot.event
async def on_ready():
    global http, worker_task
    if http is None or http.closed:
        http = aiohttp.ClientSession()
    if worker_task is None or worker_task.done():
        worker_task = asyncio.create_task(worker(), name="catlog-worker")
    await bot.change_presence(activity=discord.Activity(
        type=discord.ActivityType.watching, name=f"{PREFIX} · dumps"))
    print(f"online as {bot.user} · channels {sorted({CHANNEL_ID, *CHANNEL_IDS} - {0})}")


async def enqueue(message, jobs, engine):
    """Queue jobs against a given engine (None = auto-detect)."""
    if queue.maxsize and queue.qsize() + len(jobs) > queue.maxsize:
        await safe_reply(message, "The job queue is full. Try again shortly.")
        return
    try:
        allowed = daylimit.reserve(message.author.id, len(jobs))
    except (sqlite3.Error, OSError):
        LOG.exception("daily limit storage failed")
        await safe_reply(message, daylimit.ERROR_MESSAGE)
        return
    if not allowed:
        await safe_reply(message, daylimit.LIMIT_MESSAGE)
        return
    timer = DeliveryTimer(lambda text: safe_reply(message, content=text),
                          jobs=len(jobs), ahead=getattr(queue, '_unfinished_tasks', queue.qsize())).start()
    for j in jobs:
        j["timer"] = timer
        j["message"] = message
        j["engine"] = engine
        await queue.put(j)
    # The timer is background-only; no status request is awaited here.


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

    @discord.ui.button(label="orvyn", style=discord.ButtonStyle.secondary)
    async def orvyn(self, interaction, button):
        await self._pick(interaction, "orvyn")

    @discord.ui.button(label="voltfuscator", style=discord.ButtonStyle.secondary)
    async def volt(self, interaction, button):
        await self._pick(interaction, "volt")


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