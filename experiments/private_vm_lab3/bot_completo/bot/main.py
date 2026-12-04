"""CatLog Discord bot — prefix commands only (no slash commands).

Commands
--------
``.l``      run CatLog on an attached script **or** on a link in the message
``.get``    fetch a script from a link and send it back, untouched
``.detect``  (with an attachment) name the obfuscator, nothing is executed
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
from catlog.output import prepare_output, random_name, failure_message, brand_lua  # noqa: E402
from catlog.file_policy import protected_name, protected_url  # noqa: E402
from catlog import daylimit
from catlog.engines import detect as select_engine  # noqa: E402

from . import ui, views  # noqa: E402
from .archive import is_zip, read_zip  # noqa: E402
from .code import extract_code, has_code, FENCE, INLINE  # noqa: E402
from .fetch import fetch, find_url, script_body_error  # noqa: E402
from .config import Config
from .detector import best as detect_obfuscator
from .runner import JobResult, engine_available, engine_problem, run_job, run_obfuscation

LOG = logging.getLogger("catlog.bot")

ALLOWED = {".lua", ".luau", ".txt", ".zip"}
PART_LIMIT = 6 * 1024 * 1024   # Discord refuses anything much bigger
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
    intents.message_content = True      # required for prefix commands
    intents.guild_reactions = False     # buttons, not reactions
    intents.voice_states = False        # no voice support, by design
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
        # An unset allowlist retains this bot's previous unrestricted behavior.
        # When set, ignore messages from every channel outside the allowlist.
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

    # -- guards ------------------------------------------------------------
    def check_user(self, user_id: int) -> str | None:
        # Trusted users (BOT_NO_RATELIMIT + the repo owner) skip the queue
        # guards entirely; they still share the global concurrency cap.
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
    result = await fetch(url, max_bytes=limit)
    if result.ok and protected_url(result.url):
        return None, "", "That filename is protected"
    if not result.ok or result.data is None:
        return None, url, result.error or "that link could not be fetched"
    error = script_body_error(result.data)
    if error:
        return None, url, error
    name = url.rstrip("/").rsplit("/", 1)[-1] or "link.lua"
    return result.data, name, ""


def _strip_code(content: str) -> str:
    """The message without its code blocks, so a URL inside the script is not a link."""
    return INLINE.sub("", FENCE.sub("", content))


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


async def _send_archive_extras(ctx: commands.Context, extras: list[tuple[str, bytes]]) -> None:
    """Deliver every admitted archive entry in Discord-sized batches."""
    for start in range(0, len(extras), 10):
        batch = extras[start:start + 10]
        files = [discord.File(fp=io.BytesIO(blob), filename=random_name(name))
                 for name, blob in batch]
        await ctx.reply(content="Additional files from the archive (unchanged, not dumped):",
                        files=files, mention_author=False)


def _delivery_payload(result: JobResult) -> bytes | None:
    """Clean tracer comments without rewriting static loader source or invalid bytes."""
    payload = result.output
    if not payload:
        return payload
    if result.status.startswith(("finished: orvyn", "finished: volt", "Voltfuscator partial:")):
        return brand_lua(payload)
    return prepare_output(payload, result.status if not result.ok else "")


def _preview_text(payload: bytes) -> str:
    """A short code preview to place immediately above the uploaded dump."""
    lines = payload.decode("utf-8", "replace").splitlines()[:3]
    if not lines:
        return ""
    # Discord's message limit is 2000 chars; clipping each preview line keeps
    # the three-line preview well below it even for minified dumps.
    lines = [line if len(line) <= 500 else line[:497] + "..." for line in lines]
    return "```lua\n" + "\n".join(lines) + "\n```"


async def _send_static_artifacts(ctx, recovered):
    """One archive retains candidate filenames and all report/hash associations."""
    import zipfile
    archive_buffer = io.BytesIO()
    with zipfile.ZipFile(archive_buffer, 'w', zipfile.ZIP_DEFLATED) as archive:
        for name, blob in recovered:
            if Path(name).name == name and not protected_name(name):
                archive.writestr(name, blob)
    archive_buffer.seek(0)
    await ctx.reply(content='Static extraction candidates and provenance; not full source recovery.',
                    file=discord.File(archive_buffer, filename=random_name('static_artifacts.zip')),
                    mention_author=False)


def _result_embed(result: JobResult, source_name: str, cfg: Config) -> discord.Embed:
    colour = ui.OK if result.ok and result.status.startswith("finished") else ui.WARN
    fields = [
        ("Run status", result.status or "unknown", False),
        ("Time", ui.human_seconds(result.seconds), True),
        ("Output", ui.human_bytes(len(result.output or b"")), True),
    ]
    if result.recovered and not result.output:
        # Only when nothing else survived the run; the .lua result speaks
        # for itself and raw .bin fragments next to it are just noise.
        fields.append(("Recovered payloads",
                       ", ".join(f"`{n}` ({ui.human_bytes(len(d))})" for n, d in result.recovered[:6]),
                       False))
    reason = result.status.replace("`", "'").replace("\n", " ")[:300]
    attachment_note = ""
    if result.output:
        attachment_note = ("\nThe static loader is attached." if result.status.startswith("static loader recovered;")
                           else "\nLexically normalized input is attached; candidates are separate."
                           if result.status.startswith("Generic static partial:")
                           else "\nA partial trace is attached.")
    description = (f"Input: `{source_name}`\nThe result is attached." if result.ok else
                   f"```\n-- CatLog could not finish: {reason or 'reason unavailable'}\n```\n"
                   f"Input: `{source_name}`" + attachment_note)
    return ui.embed(
        "CatLog finished" if result.ok else "CatLog could not finish",
        description,
        colour=colour, fields=fields,
        footer="Powered by CatLog · .help for commands")


# ---------------------------------------------------------------------------
# commands
# ---------------------------------------------------------------------------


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
        """Dump an obfuscated script in a fake environment that tries to be as Roblox as possible."""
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
        data, file_name, problem = await _source_of(ctx)
        if data is None:
            await ctx.reply(embed=ui.embed("I cannot use that", problem, colour=ui.WARN))
            return

        # A zip is opened here, in memory, and its files are handed back to you
        # as ordinary attachments. Nothing is extracted to disk.
        source, source_name, extras, skipped = data, file_name, [], []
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
            extras = archive.extras(main_entry)

        selected_engine = select_engine(source.decode('utf-8', 'replace'))
        if selected_engine == 'envlog':
            problem = engine_problem()
            if problem:
                await ctx.reply(embed=ui.embed('Engine unavailable', problem, colour=ui.BAD))
                return
        b.busy.add(ctx.author.id)
        try:
            async with b.sem:
                thinking = await ctx.reply(embed=ui.embed(
                    "Running CatLog…", f"`{source_name}` · "
                    f"{ui.human_bytes(len(source))} · usually a few seconds."))
                result = await run_job(source, timeout=b.cfg.job_timeout,
                                      max_output=b.cfg.max_output_bytes,
                                      name=source_name if "." in source_name else "input.lua",
                                      engine=selected_engine)
                # Comment lexing / optional compilation can take time on large
                # dumps; do not block unrelated Discord jobs on the event loop.
                payload = await asyncio.to_thread(_delivery_payload, result)
                extras = [(name, blob) for name, blob in extras if not protected_name(name)]
                embed = _result_embed(result, source_name, b.cfg)
                if extras:
                    embed.add_field(
                        name="From the same zip",
                        value=ui.clip("\n".join(f"• `{n}`" for n, _ in extras), 1024),
                        inline=False)
                if skipped:
                    embed.add_field(
                        name="Not read",
                        value=ui.clip("\n".join(f"• {s}" for s in skipped[:6]), 1024),
                        inline=False)
                if payload:
                    try:
                        files = _result_files(payload, result.output_name or "catlog_result.lua")
                    except ValueError:
                        await thinking.edit(embed=ui.embed(
                            "Output too large to attach",
                            "The output needs more than ten attachment parts; no complete file was sent.",
                            colour=ui.WARN))
                        return
                    # Discord allows 10 files per message. Do not silently
                    # discard entries that do not fit in the first batch.
                    room = max(0, 10 - len(files))
                    for name, blob in extras[:room]:
                        files.append(discord.File(fp=io.BytesIO(blob), filename=random_name(name)))
                    remaining_extras = extras[room:]
                    if result.ok:
                        label = {'envlog': 'env logger', 'orvyn': 'orvyn devirtualizer',
                                 'prom': 'prometheus', 'volt': 'voltfuscator unpacker'}.get(selected_engine, selected_engine)
                        content = (f"**`{files[0].filename}`**\n\n`{label}` · "
                                   f"`{len(payload.splitlines()):,} lines` · "
                                   f"`{len(payload)/1024:.1f} KB` · `{result.seconds:.2f}s`")
                    else:
                        content = f"**`{files[0].filename}`**\n\n{failure_message(result.status)}"
                    if len(files) > 1 and files[0].filename.endswith(".part01"):
                        content += "\nOrdered .part files must be concatenated to reconstruct the original result."
                    if skipped:
                        content += f"\n{len(skipped)} archive entries were not read; check archive limits and filenames."
                    if remaining_extras:
                        content += "\nAdditional archive files follow in separate messages."
                    await ctx.reply(content=content, files=files, mention_author=False)
                    await _send_archive_extras(ctx, remaining_extras)
                    if result.status.startswith('Generic static partial:') and result.recovered:
                        await _send_static_artifacts(ctx, result.recovered)
                    await thinking.delete()
                else:
                    await _send_archive_extras(ctx, extras)
                    if result.status.startswith('Generic static partial:') and result.recovered:
                        await _send_static_artifacts(ctx, result.recovered)
                    elif result.recovered:
                        files = [discord.File(fp=io.BytesIO(blob), filename=random_name(name))
                                 for name, blob in result.recovered[:10] if not protected_name(name)]
                        if files:
                            await ctx.reply(content="Recovered runtime artifacts (not necessarily original source):",
                                            files=files, mention_author=False)
                    await thinking.edit(embed=embed)
        finally:
            b.busy.discard(ctx.author.id)
            b.cooldown[ctx.author.id] = time.monotonic()

    @b.command(name="obf")
    @commands.max_concurrency(1, per=commands.BucketType.user, wait=False)
    async def obfuscate_cmd(ctx: commands.Context) -> None:
        """Package Luau for a Roblox executor without executing the submitted code."""
        refusal = b.check_user(ctx.author.id)
        if refusal:
            await ctx.reply(embed=ui.embed("Not right now", refusal, colour=ui.WARN), mention_author=False)
            return
        b.busy.add(ctx.author.id)
        try:
            if not await _reserve_job(ctx):
                return
            async with b.sem:
                data, file_name, problem = await _source_of(ctx)
                if data is None:
                    await ctx.reply(embed=ui.embed("Nothing to obfuscate",
                        "Use `.obf` with a .lua/.luau/.txt attachment, a code block, a reply or a raw link. "
                        + (problem or ""), colour=ui.WARN), mention_author=False)
                    return
                if is_zip(data):
                    await ctx.reply("Use one Lua/Luau script, not a ZIP archive.", mention_author=False)
                    return
                result = await run_obfuscation(data, timeout=min(30, b.cfg.job_timeout),
                                               max_output=b.cfg.max_output_bytes)
                if not result.ok or not result.output:
                    await ctx.reply(embed=ui.embed("Obfuscation could not finish", result.status,
                                                   colour=ui.WARN), mention_author=False)
                    return
                try:
                    files = _result_files(result.output, "obfuscated.lua")
                except ValueError:
                    await ctx.reply("The obfuscated output is too large to attach; no file was sent.", mention_author=False)
                    return
                content = ("Catmio VM v7 · limited Luau subset · one-line buffer bytecode. "
                           "Compiled without executing your script. Client-side protection is reversible; no unbreakable guarantee.")
                if len(files)>1:
                    content += " Concatenate the ordered .part files before execution."
                await ctx.reply(content=content, files=files, mention_author=False)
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
            "Catmio · Help", "`.l`\n`.obf`\n`.get`\n`.detect`\n`.links`\n`.help`",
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
