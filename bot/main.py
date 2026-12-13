"""CatLog Discord bot — prefix commands only (no slash commands).

Commands
--------
``.l``      run CatLog on an attached script **or** on a link in the message
``.get``    fetch a script from a link and send it back, untouched
``.detect``  (with an attachment) name the obfuscator, nothing is executed
``.obf``    obfuscate a script (levels: light, normal, max)
``.deobf``  reverse a catmio-obf loader to its original source
``.links``   every official link
``.support`` send the support server invite
``.help``    commands and how to reach a human (two pages)

Security rules enforced here
----------------------------
* Child processes are limited to the CatLog engine and started
  with argument lists in ``runner.py``. No shell or user-built command is used.
* Nothing in this package reads or returns the bot token, the environment, the
  working tree, or this file. There is no eval/exec/shell/cat/ls command, on
  purpose, and adding one would be the vulnerability.
* Every error shown to a user is a fixed sentence. Tracebacks go to the log,
  never to Discord.
* One job per user at a time, a global concurrency cap, and a cooldown.
"""
from __future__ import annotations

import asyncio
import hashlib
import io
import logging
import re
import sqlite3
import time

import sys
from pathlib import Path

import discord
from discord.ext import commands

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from catlog.output import random_name  # noqa: E402
from catlog.file_policy import protected_name, protected_url  # noqa: E402
from catlog import daylimit
from bot.timing import DeliveryTimer
from catlog.delivery import prepare_delivery  # noqa: E402
from catlog.recovery import known_input, can_recover_without_runtime  # noqa: E402
from catlog.engines import detect as select_engine  # noqa: E402

from urllib.parse import urlsplit  # noqa: E402

from . import ui  # noqa: E402
from .archive import is_zip, read_zip  # noqa: E402
from .code import extract_code, has_code, FENCE, INLINE  # noqa: E402
from .fetch import fetch, find_url, script_body_error  # noqa: E402
from .config import Config
from .detector import best as detect_obfuscator
from .runner import JobResult, engine_problem, run_job

LOG = logging.getLogger("catlog.bot")

ALLOWED = {".lua", ".luau", ".txt", ".zip"}
PART_LIMIT = 6 * 1024 * 1024    
MAX_ATTACHMENT_BYTES = 4 * 1024 * 1024


def build_intents() -> discord.Intents:
    """The intents this bot actually needs — and nothing else.

    ``Intents.default()`` leaves **message_content** off, and a prefix bot with
    that off never sees a command: Discord sends empty content and the command
    silently does not exist. That is why it is turned on explicitly here. It has
    to be enabled in the Developer Portal as well (Bot -> Message Content
    Intent); if it is not, Discord refuses the connection and ``run.py`` explains
    exactly that instead of dumping a traceback.

    Nothing else is requested: no members, no presences, no reactions. The bot
    reads messages in the channels it is allowed to read and answers them.
    """
    intents = discord.Intents.default()
    intents.message_content = True       
    intents.guild_reactions = False      
    intents.voice_states = False         
    return intents


def silence_voice_warnings() -> None:
    """Stop discord.py from advertising a feature this bot does not have.

    discord.py 2.7 warns at client construction that PyNaCl/davey are missing
    and "voice will NOT be supported". CatLog has no voice code at all — no
    ``connect``, no audio, no ``VoiceClient`` — so the warning is noise about a
    feature that was never offered. The flags exist for exactly this; voice
    channels still raise a clear RuntimeError if anything ever tries to use them.
    """
    discord.VoiceClient.warn_nacl = False
    discord.VoiceClient.warn_dave = False


class CatLogBot(commands.Bot):
    def __init__(self, cfg: Config) -> None:
        silence_voice_warnings()
        super().__init__(command_prefix=".", intents=build_intents(),
                         help_command=None, allowed_mentions=None)
        self.cfg = cfg
        self.sem = asyncio.Semaphore(cfg.concurrency)
        self.busy: set[int] = set()
        self.cooldown: dict[int, float] = {}
        self.links = cfg.links()

    async def on_message(self, message: discord.Message) -> None:
         
         
        if message.author.bot:
            return
        if self.cfg.channel_ids and message.channel.id not in self.cfg.channel_ids:
            return
        await self.process_commands(message)

    async def on_ready(self) -> None:
        LOG.info("logged in as %s (%s)", self.user, getattr(self.user, "id", "?"))
        if not self.intents.message_content:
            LOG.error("message_content intent is off: prefix commands will not work")
        await self.change_presence(activity=discord.Activity(
            type=discord.ActivityType.watching, name="obfuscated scripts · .help"))

    async def on_command_error(self, ctx: commands.Context, error: Exception) -> None:
        if isinstance(error, commands.CommandNotFound):
            return
        LOG.warning("command error: %s", type(error).__name__)
        await ctx.reply(embed=ui.embed("That did not work",
                                       "Something went wrong on my side. Try again, and if it "
                                       "keeps failing use `.support`.", colour=ui.BAD),
                        mention_author=False)

     
    def check_user(self, user_id: int) -> str | None:
         
         
        if user_id in self.cfg.no_ratelimit_ids:
            return None
        now = time.monotonic()
        if user_id in self.busy:
            return "You already have a job running. Wait for it to finish."
        last = self.cooldown.get(user_id, 0.0)
        if self.cfg.cooldown_seconds and now - last < self.cfg.cooldown_seconds:
            wait = int(self.cfg.cooldown_seconds - (now - last)) + 1
            return f"Cooldown: try again in {wait}s."
        return None


bot: CatLogBot = None  # type: ignore[assignment]


def _get_bot() -> CatLogBot:
    return bot


async def _reserve_job(ctx: commands.Context) -> bool:
    try:
        allowed = daylimit.reserve(ctx.author.id)
    except (sqlite3.Error, OSError):
        LOG.exception("daily limit storage failed")
        await ctx.reply(daylimit.ERROR_MESSAGE)
        return False
    if not allowed:
        await ctx.reply(daylimit.LIMIT_MESSAGE)
        return False
    return True


def _attachment_of(ctx: commands.Context) -> discord.Attachment | None:
    """The attachment to work on: this message's, or the one you replied to."""
    if ctx.message.attachments:
        return ctx.message.attachments[0]
    replied = getattr(ctx.message, "reference", None)
    resolved = getattr(replied, "resolved", None) if replied else None
    files = getattr(resolved, "attachments", None) or []
    return files[0] if files else None


async def _source_of(ctx: commands.Context) -> tuple[bytes | None, str, str]:
    """(bytes, name, error) from an attachment, pasted code, or a link.

    In that order: an attachment is unambiguous, pasted code is what the person
    clearly wants dumped, and a link is the one source that leaves the machine,
    so it goes last. The URL is searched for in the text *outside* the code
    block, so a script that itself contains a URL is never mistaken for a link.
    """
    limit = getattr(getattr(getattr(ctx, 'bot', None), 'cfg', None), 'max_input_bytes', MAX_ATTACHMENT_BYTES)
    attachment = _attachment_of(ctx)
    if attachment is not None:
        data = await _download(attachment, limit)
        if data is None:
            return None, attachment.filename, "I cannot read that file"
        return data, attachment.filename, ""
    pasted = extract_code(ctx.message.content, ".")
    if not pasted:
        reference = getattr(ctx.message, "reference", None)
        replied = getattr(reference, "resolved", None)
        pasted = extract_code(getattr(replied, "content", "") or "", ".")
    if pasted:
        data = pasted.encode("utf-8")
        return (data, "pasted.lua", "") if len(data) <= limit else (None, "pasted.lua", "file too large")
    url = find_url(_strip_code(ctx.message.content))
    if not url:
        return None, "", "nothing to work on"
    if protected_url(url):
        return None, "", "That filename is protected"
    headers = _auth_headers(url)
    result = await fetch(url, max_bytes=limit, headers=headers or None)
    if result.ok and protected_url(result.url):
        return None, "", "That filename is protected"
    if not result.ok or result.data is None:
        return None, url, result.error or "that link could not be fetched"
    error = script_body_error(result.data)
    if error:
        return None, url, error
    name = (url.split("#", 1)[0].rstrip("/").rsplit("/", 1)[-1]
            or "link.lua").split("?")[0]
    data = result.data
    # a delivery endpoint answered JSON: the script is a field inside it
    extracted, field = _json_script_field(result.data)
    if extracted is not None:
        return extracted, name, ""
    return data, name, ""


def _strip_code(content: str) -> str:
    """The message without its code blocks, so a URL inside the script is not a link."""
    return INLINE.sub("", FENCE.sub("", content))


def _auth_headers(url: str) -> dict[str, str]:
    """Turn a #token=... fragment into an Authorization header.

    The fragment is not sent to any server (it never leaves the message), so
    a token cannot leak through a redirect: fetch() only applies these headers
    to the first hop, on the URL's original host.
    """
    fragment = ""
    try:
        fragment = urlsplit(url).fragment
    except ValueError:
        return {}
    if not fragment:
        return {}
    token = ""
    for part in fragment.replace(";", "&").split("&"):
        key, _, value = part.partition("=")
        if key.strip().lower() in ("token", "key", "apikey", "auth"):
            token = value.strip()
            break
    if not token or len(token) > 512 or len(request_headers_blocked(token)):
        return {}
    return {"Authorization": f"Bearer {token}"}


def request_headers_blocked(token: str) -> str:
    """'' when the token is plain header material; a reason otherwise."""
    if re.search(r"[\r\n]", token):
        return "invalid characters"
    return ""


_JSON_SCRIPT_KEYS = ("script", "source", "content", "lua", "code", "luascript",
                     "script_source", "script_source", "source_code", "payload")


def _json_script_field(data: bytes) -> tuple[bytes | None, str]:
    """The Lua source inside a JSON delivery response, or (None, '').

    A delivery API answers a JSON object whose Lua lives in one field. Only
    bounded, well-formed JSON with a string field that looks like Lua is
    extracted; everything else is returned untouched by the caller.
    """
    if not data or len(data) > 2 * 1024 * 1024:
        return None, ""
    head = data.lstrip(b" \t\r\n\xef\xbb\xbf")
    if not head.startswith(b"{"):
        return None, ""
    try:
        import json as _json
        obj = _json.loads(data.decode("utf-8"))
    except (ValueError, UnicodeError):
        return None, ""
    if not isinstance(obj, dict):
        return None, ""
    candidates = []
    for key in _JSON_SCRIPT_KEYS:
        value = obj.get(key)
        if isinstance(value, str) and 0 < len(value) <= 2 * 1024 * 1024:
            candidates.append((key, value))
    if not candidates:
        return None, ""
    key, value = max(candidates, key=lambda kv: len(kv[1]))
    text = value.lstrip(" \t\r\n\xef\xbb\xbf")
    if not re.match(r"(?s)(?:--.*\n|local\s|return\s|function\s|\[\[|print\s*\(|"
                    r"game\s*[.:]|loadstring|load\s*\(|assert|_G|getgenv|require)", text[:512]):
        return None, ""
    return text.encode("utf-8"), key


async def _download(attachment: discord.Attachment, limit=MAX_ATTACHMENT_BYTES) -> bytes | None:
    if protected_name(attachment.filename):
        return None
    suffix = "." + attachment.filename.rsplit(".", 1)[-1].lower() if "." in attachment.filename else ""
    if suffix not in ALLOWED:
        return None
    if attachment.size > limit:
        return None
    data = await attachment.read()
    return data if len(data) <= limit else None


def _result_files(payload: bytes, filename: str = "catlog_result.lua") -> list[discord.File]:
    """Preserve all bytes; oversized outputs are ordered, rejoinable parts.

    The old character-based splitter could exceed Discord's byte limit for
    multibyte text or an unsplittable long line, and replaced invalid UTF-8.
    Parts are not advertised as standalone scripts: join in numeric order.
    """
    if len(payload) <= PART_LIMIT:
        return [discord.File(fp=io.BytesIO(payload), filename=random_name(filename))]
    count = (len(payload) + PART_LIMIT - 1) // PART_LIMIT
    if count > 10:
        raise ValueError("output requires more than ten Discord attachments")
    base = random_name(filename)
    return [discord.File(fp=io.BytesIO(payload[i * PART_LIMIT:(i + 1) * PART_LIMIT]),
                         filename=f"{base}.part{i + 1:02d}") for i in range(count)]


def _delivery_payload(result: JobResult) -> bytes:
    """The one attached file: clean original source or banner plus reason."""
    engine = 'source' if result.status.startswith(("finished: orvyn", "finished: volt", "Voltfuscator partial:")) else 'envlog'
    return prepare_delivery(result.output, result.status, ok=result.ok, engine=engine)


def register(b: CatLogBot) -> None:
    global bot
    bot = b

    @b.command(name="daylimit")
    async def daylimit_cmd(ctx: commands.Context, *, argument: str = "") -> None:
        try:
            result = daylimit.set_enabled(ctx.author.id, argument)
        except (sqlite3.Error, OSError):
            LOG.exception("daily limit storage failed")
            result = daylimit.ERROR_MESSAGE
        await ctx.reply(result)

    @b.command(name="l")
    @commands.max_concurrency(1, per=commands.BucketType.user, wait=False)
    async def dump(ctx: commands.Context) -> None:
        """Dump an obfuscated script; the result attached is its clean original source."""
        reference = getattr(ctx.message, "reference", None)
        replied = getattr(reference, "resolved", None)
        replied_code = has_code(getattr(replied, "content", "") or "")
        if (_attachment_of(ctx) is None and not find_url(ctx.message.content)
                and not has_code(ctx.message.content) and not replied_code):
            await ctx.reply(embed=ui.embed(
                "Attach a file, paste the code, or send a link",
                "Use `.l` with the script attached, pasted inside a code block, as a "
                "reply to a message that has one, or with a link — including a whole "
                "`loadstring(game:HttpGet(...))()` line.",
                fields=[("Links", ui.link_lines(b.links) or "—", False)]))
            return
        refusal = b.check_user(ctx.author.id)
        if refusal:
            await ctx.reply(embed=ui.embed("Not right now", refusal, colour=ui.WARN))
            return
        if not await _reserve_job(ctx):
            return
        timer = DeliveryTimer(lambda text: ctx.reply(content=text, mention_author=False)).start()
        delivered = False
        async def send_result(files):
            if not await timer.attach(files):
                await ctx.reply(content=None, files=files, mention_author=False)
        try:
            data, file_name, problem = await _source_of(ctx)
            if data is None:
                await ctx.reply(embed=ui.embed("I cannot use that", problem, colour=ui.WARN))
                return

             
             
            source, source_name, skipped = data, file_name, []
            if is_zip(data):
                archive = read_zip(data)
                skipped = archive.skipped
                main_entry = archive.pick_main()
                if main_entry is None:
                    await ctx.reply(embed=ui.embed(
                        "That zip has no script in it",
                        "I look for `.lua`, `.luau` and `.txt` inside, and I will not "
                        "follow paths that point outside the archive.",
                        colour=ui.WARN,
                        fields=[("Skipped", "\n".join(f"• {s}" for s in skipped[:8]) or "—", False)]))
                    return
                source = main_entry.text.encode("utf-8", "surrogateescape")
                source_name = main_entry.name

            selected_engine = select_engine(source.decode('utf-8', 'replace'))
            if selected_engine == 'envlog' and not (known_input(source) or can_recover_without_runtime(source)):
                problem = engine_problem()
                if problem:
                    payload = prepare_delivery(None, problem, ok=False)
                    await send_result(_result_files(payload))
                    delivered = True
                    return
            b.busy.add(ctx.author.id)
            try:
                async with b.sem:
                    timer.activate()
                     
                    result = await run_job(source, timeout=b.cfg.job_timeout,
                                          max_output=b.cfg.max_output_bytes,
                                          name=source_name if "." in source_name else "input.lua",
                                          engine=selected_engine)
                     
                     
                    payload = await asyncio.to_thread(_delivery_payload, result)
                    # One result file only: the clean original source, or the
                    # banner plus an honest reason. The other zip members are
                    # the user's own obfuscated files; re-attaching them raw
                    # would deliver obfuscator output as a "result".
                    try:
                        files = _result_files(payload, result.output_name or "catlog_result.lua")
                    except ValueError:
                        diagnostic = prepare_delivery(None, "output exceeds the configured size limit", ok=False)
                        await send_result(_result_files(diagnostic, "catlog_result.lua"))
                        delivered = True
                        return
                    await send_result(files)
                    delivered = True
            finally:
                b.busy.discard(ctx.author.id)
                b.cooldown[ctx.author.id] = time.monotonic()
        finally:
            timer.finish_one(delivered)

    @b.command(name="obf")
    @commands.max_concurrency(1, per=commands.BucketType.user, wait=False)
    async def obf(ctx: commands.Context, *, argument: str = "") -> None:
        """Obfuscate a script with the layered catmio obfuscator."""
        data, file_name, problem = await _source_of(ctx)
        if data is None:
            await ctx.reply(embed=ui.embed(
                "Attach a file, paste the code, or send a link",
                "Use `.obf` with the script attached, pasted inside a code block, "
                "or as a reply to a message that has one — the same input `.l` accepts.",
                colour=ui.WARN))
            return
        level = "normal"
        extra = ""
        for word in argument.lower().replace(",", " ").split():
            if word in ("light", "normal", "max"):
                level = word
            elif word in ("strong", "heavy", "hard", "maximum"):
                level = "max"
            elif word in ("lite", "fast", "min"):
                level = "light"
            else:
                extra = word
        refusal = b.check_user(ctx.author.id)
        if refusal:
            await ctx.reply(embed=ui.embed("Not right now", refusal, colour=ui.WARN))
            return
        if not await _reserve_job(ctx):
            return
        timer = DeliveryTimer(lambda text: ctx.reply(content=text, mention_author=False)).start()
        delivered = False

        async def send_result(files):
            if not await timer.attach(files):
                await ctx.reply(content=None, files=files, mention_author=False)

        try:
            b.busy.add(ctx.author.id)
            try:
                async with b.sem:
                    timer.activate()
                    from catlog import obfuscator
                    try:
                        payload = await asyncio.to_thread(
                            obfuscator.generate, data, level,
                            max_output=b.cfg.max_output_bytes)
                    except ValueError as exc:
                        text = ("that input is too large for the obfuscator"
                                if "larger" in str(exc) else
                                "the obfuscated output does not fit the size limit; "
                                "try a lower level")
                        await send_result(_result_files(
                            prepare_delivery(None, text, ok=False), "catlog_obf.lua"))
                        delivered = True
                        return
                    if not obfuscator.looks_like_catmio_obf(payload):
                        await ctx.reply(embed=ui.embed(
                            "Not obfuscated", "the generator refused; nothing was sent",
                            colour=ui.WARN))
                        return
                    # the loader is verified before delivery: it must unpack
                    # byte-exactly to the input through the static reverser
                    try:
                        back = await asyncio.to_thread(obfuscator.unpack, payload)
                    except (ValueError, RecursionError):
                        back = None
                    if back != data:
                        await ctx.reply(embed=ui.embed(
                            "Not obfuscated",
                            "verification failed: the loader did not unpack to the "
                            "original; nothing was sent", colour=ui.WARN))
                        return
                    await send_result(_result_files(payload, "catmio_obf.lua"))
                    delivered = True
            finally:
                b.busy.discard(ctx.author.id)
                b.cooldown[ctx.author.id] = time.monotonic()
        finally:
            timer.finish_one(delivered)

    @b.command(name="deobf")
    @commands.max_concurrency(1, per=commands.BucketType.user, wait=False)
    async def deobf(ctx: commands.Context) -> None:
        """Reverse a catmio-obf loader exactly; nothing is executed."""
        data, file_name, problem = await _source_of(ctx)
        if data is None:
            await ctx.reply(embed=ui.embed(
                "Attach a file, paste the code, or send a link",
                "Use `.deobf` with a catmio-obf loader attached, pasted, or as a "
                "reply to a message that has one.",
                colour=ui.WARN))
            return
        refusal = b.check_user(ctx.author.id)
        if refusal:
            await ctx.reply(embed=ui.embed("Not right now", refusal, colour=ui.WARN))
            return
        if not await _reserve_job(ctx):
            return
        b.busy.add(ctx.author.id)
        try:
            async with b.sem:
                from catlog import obfuscator
                if not obfuscator.looks_like_catmio_obf(data):
                    top, hits = detect_obfuscator(data.decode("utf-8", "replace"))
                    await ctx.reply(embed=ui.embed(
                        "Not a catmio-obf loader",
                        ("It looks like "
                         + (top.display if top else "another obfuscator")
                         + ". `.l` handles other obfuscators; `.deobf` only reverses "
                           "loaders produced by `.obf`."), colour=ui.WARN))
                    return
                try:
                    payload = await asyncio.to_thread(obfuscator.unpack, data)
                except (ValueError, RecursionError):
                    payload = None
                if payload is None:
                    await ctx.reply(embed=ui.embed(
                        "Could not unpack it",
                        "The layer structure did not authenticate. If the file was "
                        "edited after `.obf`, obfuscate the original again.",
                        colour=ui.WARN))
                    return
                await ctx.reply(embed=ui.embed(
                    "Deobfuscated", f"`{ui.clip(file_name, 100)}` · {ui.human_bytes(len(data))} loader → "
                    f"{ui.human_bytes(len(payload))} source · nothing was executed"),
                    file=discord.File(fp=io.BytesIO(payload), filename=random_name("catmio_deobf.lua")))
        finally:
            b.busy.discard(ctx.author.id)
            b.cooldown[ctx.author.id] = time.monotonic()

    @b.command(name="detect")
    async def detect(ctx: commands.Context) -> None:
        """Name the obfuscator used, without running anything."""
        reference = getattr(ctx.message, "reference", None)
        replied = getattr(reference, "resolved", None)
        has_source = (_attachment_of(ctx) is not None or find_url(_strip_code(ctx.message.content))
                      or has_code(ctx.message.content)
                      or has_code(getattr(replied, "content", "") or ""))
        if has_source and not await _reserve_job(ctx):
            return
        data, file_name, problem = await _source_of(ctx)
        if data is None:
            await ctx.reply(embed=ui.embed(
                "Nothing to look at",
                "Use `.detect` with a script attached, pasted in a code block, "
                "a reply to one, or a link: "
                + (problem or "nothing was found"), colour=ui.WARN))
            return
        text = data.decode("utf-8", "replace")
        if is_zip(data):
            archive = read_zip(data)
            main_entry = archive.pick_main()
            if main_entry is None:
                await ctx.reply(embed=ui.embed("That zip has no script in it",
                                               "Nothing to identify.", colour=ui.WARN))
                return
            text = main_entry.text
            file_name = main_entry.name
        top, hits = detect_obfuscator(text)
        fields = [("Obfuscator", top.display if top else "unknown", True),
                  ("Confidence", f"{top.weight:.0%}" if top else "—", True),
                  ("SHA-256", f"`{hashlib.sha256(data).hexdigest()[:32]}`", False)]
        if len(hits) > 1:
            fields.append(("Could also be",
                           "\n".join(f"• {h.display} ({h.weight:.0%})" for h in hits[1:5]), False))
        await ctx.reply(embed=ui.embed(
            "Detection", f"`{file_name}`" +
            (" — read from inside the zip" if is_zip(data) else ""),
            fields=fields))

    @b.command(name="help")
    async def help_cmd(ctx: commands.Context) -> None:
        await ctx.reply(embed=ui.embed(
            "Catmio · Help",
            "`.l` dump a script\n"
            "`.get` fetch a link untouched\n"
            "`.detect` name the obfuscator\n"
            "`.obf` obfuscate (light / normal / max)\n"
            "`.deobf` reverse a catmio-obf loader\n"
            "`.links`\n`.help`",
            fields=[(".support", "Get the Catmio server invite.", False)]))

    @b.command(name="links")
    async def links_cmd(ctx: commands.Context) -> None:
        await ctx.reply(embed=ui.embed("Links", ui.link_lines(b.links) or "—"))

    @b.command(name="support")
    async def support(ctx: commands.Context) -> None:
        await ctx.reply(b.links.get("Support server", "https://discord.gg/2aDSEyhcq"))

    @b.command(name="get")
    async def get_cmd(ctx: commands.Context) -> None:
        """Fetch the script behind a link and send it back untouched."""
        url = find_url(_strip_code(ctx.message.content)) or find_url(ctx.message.content)
        if not url:
            await ctx.reply(embed=ui.embed(
                "Paste a link",
                "Use `.get` with an http(s) link in the message. "
                "It sends you the file exactly as the server gave it.",
                fields=[("Links", ui.link_lines(b.links) or "—", False)]))
            return
        if protected_url(url):
            await ctx.reply(embed=ui.embed("Not sent", "That filename is protected.", colour=ui.WARN))
            return
        refusal = b.check_user(ctx.author.id)
        if refusal:
            await ctx.reply(embed=ui.embed("Not right now", refusal, colour=ui.WARN))
            return
        if not await _reserve_job(ctx):
            return
        b.busy.add(ctx.author.id)
        try:
            async with b.sem:
                result = await fetch(url, max_bytes=b.cfg.max_input_bytes)
                if not result.ok or result.data is None:
                    await ctx.reply(embed=ui.embed("I could not fetch that", result.error,
                                                   colour=ui.WARN))
                    return
                name = (result.url.rstrip("/").rsplit("/", 1)[-1] or "script.lua").split("?")[0]
                if protected_url(result.url):
                    await ctx.reply(embed=ui.embed("Not sent", "That filename is protected.", colour=ui.WARN))
                    return
                await ctx.reply(
                    embed=ui.embed("Fetched", f"`{ui.clip(name, 200)}` · "
                                   f"{ui.human_bytes(len(result.data))}",
                                   footer="Sent exactly as received · .l to run it through CatLog"),
                    file=discord.File(fp=io.BytesIO(result.data), filename=random_name(name)))
        finally:
            b.busy.discard(ctx.author.id)
            b.cooldown[ctx.author.id] = time.monotonic()

async def start(cfg: Config) -> None:
    b = CatLogBot(cfg)
    register(b)
    await b.start(cfg.token)
