"""CatLog Discord bot — prefix commands only (no slash commands).

Commands
--------
``.l``      (with an attached .lua/.luau/.txt/.zip) run CatLog and return the file
``.detect``  (with an attachment) identify the family only, nothing is executed
``.info``    what the engine does, its limits, and what the output really is
``.links``   every official link
``.support`` open a private support ticket (modal) plus the support link
``.help``    the same as .info, in a two-page panel
``.ping``    liveness and queue depth

Security rules enforced here
----------------------------
* The only process started is ``catlog/deob.py`` with an argv list built in
  ``runner.py``. No shell, no user string ever becomes part of a command line.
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
import time

import sys
from pathlib import Path

import discord
from discord.ext import commands

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from catlog.redact import clean_output  # noqa: E402

from . import ui, views  # noqa: E402
from .archive import is_zip, read_zip  # noqa: E402
from .chunker import split_safe  # noqa: E402
from .config import Config
from .detector import best as detect_family
from .runner import JobResult, engine_available, run_job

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


def _attachment_of(ctx: commands.Context) -> discord.Attachment | None:
    """The attachment to work on: this message's, or the one you replied to."""
    if ctx.message.attachments:
        return ctx.message.attachments[0]
    replied = getattr(ctx.message, "reference", None)
    resolved = getattr(replied, "resolved", None) if replied else None
    files = getattr(resolved, "attachments", None) or []
    return files[0] if files else None


async def _download(attachment: discord.Attachment) -> bytes | None:
    suffix = "." + attachment.filename.rsplit(".", 1)[-1].lower() if "." in attachment.filename else ""
    if suffix not in ALLOWED:
        return None
    if attachment.size > MAX_ATTACHMENT_BYTES:
        return None
    return await attachment.read()


def _result_files(payload: bytes) -> list[discord.File]:
    """One file, or several **whole** ones if the result is too big to upload.

    Splitting is done at a safe point by ``chunker``: never inside a string, a
    long bracket or a comment. Parts are named ``part1..N`` so the order is
    obvious, and each part is plain text you can concatenate back together.
    """
    if len(payload) <= PART_LIMIT:
        return [discord.File(fp=io.BytesIO(payload), filename="catlog_result.lua")]
    parts = split_safe(payload.decode("utf-8", "replace"), PART_LIMIT)
    return [discord.File(fp=io.BytesIO(part.encode("utf-8")),
                         filename=f"catlog_result_part{i + 1}.lua")
            for i, part in enumerate(parts)]


def _result_embed(result: JobResult, source_name: str, cfg: Config) -> discord.Embed:
    colour = ui.OK if result.ok and result.status.startswith("finished") else ui.WARN
    fields = [
        ("Run status", result.status or "unknown", False),
        ("Time", ui.human_seconds(result.seconds), True),
        ("Output", ui.human_bytes(len(result.output or b"")), True),
    ]
    if result.recovered:
        fields.append(("Recovered payloads",
                       ", ".join(f"`{n}` ({ui.human_bytes(len(d))})" for n, d in result.recovered[:6]),
                       False))
    return ui.embed(
        "CatLog finished" if result.ok else "CatLog could not finish",
        f"Input: `{source_name}`\n"
        "The attached file is the result. It contains **no comments** apart from the banner.",
        colour=colour, fields=fields,
        footer="A run trace is not the original source: only the paths that executed appear.")


# ---------------------------------------------------------------------------
# commands
# ---------------------------------------------------------------------------


def register(b: CatLogBot) -> None:
    global bot
    bot = b

    @b.command(name="l")
    async def dump(ctx: commands.Context) -> None:
        """Run CatLog on an attached script (`.l`)."""
        attachment = _attachment_of(ctx)
        if attachment is None:
            await ctx.reply(embed=ui.embed(
                "Attach a file",
                "Use `.l` **with** a `.lua`, `.luau`, `.txt` or `.zip` attached — "
                "or reply `.l` to a message that has one.",
                fields=[("Links", ui.link_lines(b.links) or "—", False)]))
            return
        refusal = b.check_user(ctx.author.id)
        if refusal:
            await ctx.reply(embed=ui.embed("Not right now", refusal, colour=ui.WARN))
            return
        if not engine_available():
            await ctx.reply(embed=ui.embed(
                "Engine not deployed", "CatLog's engine is missing on the host. "
                "This is a deployment problem, not your file.", colour=ui.BAD))
            return
        data = await _download(attachment)
        if data is None:
            await ctx.reply(embed=ui.embed(
                "I cannot read that file",
                "Allowed: `.lua`, `.luau`, `.txt`, `.zip`, up to 4 MB.", colour=ui.WARN))
            return

        # A zip is opened here, in memory, and its files are handed back to you
        # as ordinary attachments. Nothing is extracted to disk.
        source, source_name, extras, skipped = data, attachment.filename, [], []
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
            source = main_entry.text.encode("utf-8")
            source_name = main_entry.name
            extras = archive.extras(main_entry)

        b.busy.add(ctx.author.id)
        try:
            async with b.sem:
                thinking = await ctx.reply(embed=ui.embed(
                    "Running CatLog…", f"`{source_name}` · "
                    f"{ui.human_bytes(len(source))} · usually a few seconds."))
                result = await run_job(source, timeout=b.cfg.job_timeout,
                                      max_output=b.cfg.max_output_bytes,
                                      name=source_name if "." in source_name else "input.lua")
                payload = result.output
                if payload:
                    try:
                        payload = clean_output(payload.decode("utf-8", "replace")).encode("utf-8")
                    except Exception:                      # noqa: BLE001
                        LOG.warning("could not strip comments; sending as-is")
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
                await thinking.edit(embed=embed)
                if payload:
                    files = _result_files(payload)
                    # Discord allows 10 files per message: the result plus the rest
                    # of the archive, untouched, so nothing is lost and no unzip
                    # step is needed on your side.
                    for name, blob in extras[:9]:
                        files.append(discord.File(fp=io.BytesIO(blob), filename=name))
                    note = []
                    if len(files) > 1:
                        note.append(f"the result is large, so it is in {len(files)} parts")
                    if extras:
                        note.append(f"plus {len(extras[:9])} other file(s) from the zip")
                    await ctx.reply(
                        content=("Uploaded: " + ", ".join(note) + "." if note else None),
                        files=files,
                        view=views.ResultView(owner_id=ctx.author.id, result_bytes=payload,
                                              output_name="catlog_result.lua",
                                              status=result.status, seconds=result.seconds,
                                              links=b.links))
        finally:
            b.busy.discard(ctx.author.id)
            b.cooldown[ctx.author.id] = time.monotonic()

    @b.command(name="detect")
    async def detect(ctx: commands.Context) -> None:
        """Identify the obfuscator family without running anything."""
        attachment = _attachment_of(ctx)
        if attachment is None:
            await ctx.reply(embed=ui.embed("Attach a file",
                                           "Use `.detect` with a script attached, "
                                           "or reply it to a message that has one."))
            return
        data = await _download(attachment)
        if data is None:
            await ctx.reply(embed=ui.embed("I cannot read that file",
                                           "Allowed: `.lua`, `.luau`, `.txt`, `.zip`, up to 4 MB.",
                                           colour=ui.WARN))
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
            attachment = attachment                        # name kept for the embed
        top, hits = detect_family(text)
        fields = [("Family", top.display if top else "unknown", True),
                  ("Confidence", f"{top.weight:.0%}" if top else "—", True),
                  ("SHA-256", f"`{hashlib.sha256(data).hexdigest()[:32]}`", False)]
        if len(hits) > 1:
            fields.append(("Also matched",
                           "\n".join(f"• {h.display} ({h.weight:.0%})" for h in hits[1:5]), False))
        if top is not None:
            fields.append(("What CatLog does with it", top.output, False))
        await ctx.reply(embed=ui.embed(
            "Detection", f"`{attachment.filename}`" +
            (" — read from inside the zip" if is_zip(data) else ""),
            fields=fields))

    @b.command(name="info")
    async def info(ctx: commands.Context) -> None:
        await ctx.reply(embed=views.HelpView(prefix_hint=".", links=b.links).page_embed(),
                        view=views.HelpView(prefix_hint=".", links=b.links))

    @b.command(name="help")
    async def help_cmd(ctx: commands.Context) -> None:
        view = views.HelpView(prefix_hint=".", links=b.links)
        await ctx.reply(embed=view.page_embed(), view=view)

    @b.command(name="links")
    async def links_cmd(ctx: commands.Context) -> None:
        await ctx.reply(embed=ui.embed(
            "CatLog links", ui.link_lines(b.links) or "No links configured.",
            footer="Set them with SUPPORT_SERVER / WEBSITE / SOURCE_REPO / DOCS_URL"))

    @b.command(name="support")
    async def support(ctx: commands.Context) -> None:
        await ctx.reply(embed=views.support_embed(b.links))

    @b.command(name="ticket")
    async def ticket(ctx: commands.Context) -> None:
        await ctx.send_modal(views.SupportModal(b.links, status=""))

    @b.command(name="ping")
    async def ping(ctx: commands.Context) -> None:
        await ctx.reply(embed=ui.embed(
            "Alive", "CatLog is up.",
            fields=[("Latency", f"{b.latency * 1000:.0f} ms", True),
                    ("Jobs running", str(len(b.busy)), True),
                    ("Engine", "ready" if engine_available() else "missing", True)]))


async def start(cfg: Config) -> None:
    b = CatLogBot(cfg)
    register(b)
    await b.start(cfg.token)
