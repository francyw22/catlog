"""Functional tests for the bot's own logic: zips, splitting, names, replies.

These do not need a Discord connection and do not run the engine (the security
suite covers the engine side). Everything here is the part that turns an
attachment into files, which is where a quiet bug costs a user their upload.

    python tests/test_bot.py
"""
from __future__ import annotations

import io
import os
import sys
import unittest
import zipfile
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "catlog"))

from bot.archive import PER_FILE, is_zip, read_zip          # noqa: E402
from bot.chunker import split_safe                          # noqa: E402


def make_zip(files: dict[str, str | bytes], *, method: int = zipfile.ZIP_DEFLATED) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", method) as z:
        for name, data in files.items():
            z.writestr(name, data)
    return buf.getvalue()


class ZipHandling(unittest.TestCase):
    def test_plain_script_is_not_a_zip(self) -> None:
        self.assertFalse(is_zip(b'print("hi")'))

    def test_detects_zip(self) -> None:
        self.assertTrue(is_zip(make_zip({"a.lua": "x"})))

    def test_entry_point_is_chosen(self) -> None:
        data = make_zip({"pkg/util.lua": "return 1",
                         "pkg/init.lua": 'print("main")',
                         "pkg/other.lua": "return 2"})
        archive = read_zip(data)
        self.assertEqual(archive.pick_main().name, "pkg/init.lua")
        self.assertEqual(archive.entries[0].name, "pkg/init.lua", "main must be first")

    def test_biggest_script_wins_without_an_entry_point(self) -> None:
        data = make_zip({"a.lua": "x" * 10, "b.lua": "y" * 500, "c.lua": "z" * 20})
        self.assertEqual(read_zip(data).pick_main().name, "b.lua")

    def test_directories_are_ignored(self) -> None:
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, "w") as z:
            z.writestr("pkg/", "")
            z.writestr("pkg/a.lua", "return 1")
        archive = read_zip(buf.getvalue())
        self.assertEqual([e.name for e in archive.entries], ["pkg/a.lua"])

    def test_extras_exclude_the_main_file(self) -> None:
        data = make_zip({"init.lua": "print(1)", "lib.lua": "return 2", "huge.lua": "return 3"})
        archive = read_zip(data)
        main = archive.pick_main()
        names = [n for n, _ in archive.extras(main)]
        self.assertNotIn(main.name, names)
        self.assertEqual(sorted(names), ["huge.lua", "lib.lua"])
        self.assertTrue(all(isinstance(blob, bytes) for _, blob in archive.extras(main)))

    def test_binary_and_markdown_are_skipped_not_guessed(self) -> None:
        data = make_zip({"a.lua": "return 1", "pic.png": b"\x89PNG\r\n", "notes.md": "# hi"})
        archive = read_zip(data)
        self.assertEqual([e.name for e in archive.entries], ["a.lua"])
        self.assertEqual(len(archive.skipped), 2)

    def test_corrupt_zip_does_not_raise(self) -> None:
        archive = read_zip(b"PK\x03\x04this is not really a zip")
        self.assertFalse(archive)
        self.assertTrue(archive.skipped)

    def test_too_many_files_is_capped(self) -> None:
        data = make_zip({f"f{i}.lua": "return 1" for i in range(120)})
        archive = read_zip(data)
        self.assertLessEqual(len(archive.entries), 40)
        self.assertTrue(archive.skipped)

    def test_oversize_member_refused_by_header(self) -> None:
        big = "x" * (PER_FILE + 1)
        archive = read_zip(make_zip({"big.lua": big}, method=zipfile.ZIP_STORED))
        self.assertEqual(archive.entries, [])
        self.assertTrue(any("big.lua" in s for s in archive.skipped))

    def test_windows_separators_are_normalised_not_escaped(self) -> None:
        data = make_zip({"pkg\\sub\\a.lua": "return 1"})
        archive = read_zip(data)
        self.assertEqual([e.name for e in archive.entries], ["pkg/sub/a.lua"])


class Splitting(unittest.TestCase):
    def test_small_source_is_one_part(self) -> None:
        self.assertEqual(split_safe("print(1)\n", 1000), ["print(1)\n"])

    def test_parts_rebuild_the_source(self) -> None:
        src = "local t = {}\n" * 50_000
        parts = split_safe(src, 100_000)
        self.assertGreater(len(parts), 1)
        self.assertEqual("".join(parts), src)
        self.assertTrue(all(len(p) <= 200_000 for p in parts))

    def test_never_cuts_inside_a_string(self) -> None:
        src = 'local s = "' + "a" * 200_000 + '"\nprint(s)\n'
        parts = split_safe(src, 50_000)
        self.assertEqual("".join(parts), src)
        for part in parts:                       # a cut would leave one unbalanced quote
            self.assertEqual(part.count('"') % 2, 0, "a cut landed inside a string")

    def test_never_cuts_inside_a_long_bracket(self) -> None:
        src = "local s = [==[\n" + ("line\n" * 50_000) + "]==]\n"
        self.assertEqual("".join(split_safe(src, 50_000)), src)


class AttachmentNames(unittest.TestCase):
    """The attachment name must never reach the filesystem."""

    def test_hostile_names_become_input(self) -> None:
        from bot.runner import _safe_name
        for hostile in ("../../etc/passwd", "; rm -rf ~", "a b c.sh", "", ".env",
                        "x" * 300 + ".lua", "script.LUA"):
            name = _safe_name(hostile)
            self.assertIn(name, {"input.lua", "input.LUA", "input.luau", "input.txt", "input.zip"},
                          f"{hostile!r} -> {name!r}")
            self.assertNotIn("/", name)
            self.assertNotIn(" ", name)

    def test_allowed_extensions_survive(self) -> None:
        from bot.runner import _safe_name
        self.assertEqual(_safe_name("my script.lua"), "input.lua")
        self.assertEqual(_safe_name("weird.luau"), "input.luau")
        self.assertEqual(_safe_name("pack.zip"), "input.zip")


class ReplyAttachment(unittest.TestCase):
    def test_falls_back_to_the_replied_message(self) -> None:
        from bot.main import _attachment_of
        attachment = object()
        ctx = SimpleNamespace(message=SimpleNamespace(
            attachments=[],
            reference=SimpleNamespace(resolved=SimpleNamespace(attachments=[attachment]))))
        self.assertIs(_attachment_of(ctx), attachment)

    def test_own_attachment_wins(self) -> None:
        from bot.main import _attachment_of
        own = object()
        ctx = SimpleNamespace(message=SimpleNamespace(
            attachments=[own],
            reference=SimpleNamespace(resolved=SimpleNamespace(attachments=[object()]))))
        self.assertIs(_attachment_of(ctx), own)

    def test_no_attachment_anywhere(self) -> None:
        from bot.main import _attachment_of
        ctx = SimpleNamespace(message=SimpleNamespace(attachments=[], reference=None))
        self.assertIsNone(_attachment_of(ctx))


class Startup(unittest.TestCase):
    """The two warnings in the user's log, turned into tests so they stay fixed."""

    def test_message_content_intent_is_on(self) -> None:
        from bot.main import build_intents
        intents = build_intents()
        self.assertTrue(intents.message_content,
                        "a prefix bot without message_content sees no commands at all")
        self.assertTrue(intents.guilds)

    def test_no_privileged_intent_is_asked_for_by_accident(self) -> None:
        from bot.main import build_intents
        intents = build_intents()
        for name in ("members", "presences", "guild_reactions", "voice_states"):
            self.assertFalse(getattr(intents, name), f"{name} is not needed")
        self.assertTrue(intents.dm_messages, "`.l` in a DM is useful and needs nothing extra")

    def test_voice_warnings_are_disabled(self) -> None:
        """discord.py 2.7 warns about PyNaCl/davey; this bot has no voice code."""
        import discord
        import logging
        from bot.main import silence_voice_warnings, CatLogBot
        from bot.config import Config

        records: list[str] = []

        class Collect(logging.Handler):
            def emit(self, record: logging.LogRecord) -> None:
                records.append(record.getMessage())

        logger = logging.getLogger("discord.client")
        handler = Collect()
        logger.addHandler(handler)
        try:
            silence_voice_warnings()
            CatLogBot(Config.from_env())          # this is what logs the warnings
        finally:
            logger.removeHandler(handler)
        noisy = [r for r in records if "voice will NOT be supported" in r]
        self.assertEqual(noisy, [], f"voice warnings still logged: {noisy}")
        self.assertFalse(discord.VoiceClient.warn_nacl)
        self.assertFalse(discord.VoiceClient.warn_dave)

    def test_there_is_no_voice_code_to_support(self) -> None:
        """The warning is only silenced because the feature is genuinely absent."""
        for path in (ROOT / "bot").glob("*.py"):
            text = path.read_text()
            for word in ("VoiceClient(", "channel.connect(", ".play(", "voice_states=True"):
                self.assertNotIn(word, text, f"{path.name} uses voice: {word}")

    def test_startup_reports_missing_binaries(self) -> None:
        import run
        import binpath
        saved = (binpath.BIN, binpath.LOCAL, os.environ.get("LUAU_BIN"))
        binpath.BIN = binpath.LOCAL = "/nonexistent-catlog-bin"
        os.environ["LUAU_BIN"] = "/nonexistent-catlog-bin"
        try:
            problems = run.check_luau()
        finally:
            binpath.BIN, binpath.LOCAL = saved[0], saved[1]
            if saved[2] is None:
                os.environ.pop("LUAU_BIN", None)
            else:
                os.environ["LUAU_BIN"] = saved[2]
        self.assertEqual(len(problems), 2, problems)
        self.assertTrue(any("luau" in p for p in problems))
        self.assertTrue(any("build_luau.sh" in p for p in problems),
                        "the message must say how to fix it")


class Deployment(unittest.TestCase):
    def test_binaries_are_executable_and_match_this_cpu(self) -> None:
        """Executable is not enough: a binary for another CPU dies at run time."""
        import binpath
        for name in ("luau", "luau-compile"):
            path = binpath.tool(name)
            if not path or not os.path.isfile(path):
                self.skipTest(f"{name} not built here (run scripts/build_luau.sh)")
            self.assertTrue(os.access(path, os.X_OK), f"{path} is not executable")
            self.assertIsNone(binpath.arch_problem(path), path)

    def test_engine_reports_ready(self) -> None:
        from bot.runner import engine_available
        if not engine_available():
            self.skipTest("engine not installed on this host (scripts/build_luau.sh)")
        self.assertTrue(engine_available())

    def test_no_binary_is_committed(self) -> None:
        """Binaries are per-CPU: committing one breaks everyone else's host."""
        import subprocess
        try:
            tracked = subprocess.run(["git", "ls-files", "catlog/bin"], cwd=ROOT,
                                     capture_output=True, text=True, timeout=20).stdout.split()
        except (OSError, subprocess.SubprocessError):
            self.skipTest("git not available")
        self.assertEqual(tracked, [], f"binaries are tracked by git: {tracked}")

    def test_gitignore_covers_the_secrets_and_the_binaries(self) -> None:
        text = (ROOT / ".gitignore").read_text()
        self.assertIn(".env", text)
        self.assertIn("catlog/bin/luau", text)

    def test_no_env_file_is_committed(self) -> None:
        self.assertFalse((ROOT / ".env").exists(), "an .env in the tree would leak the token")

    def test_no_leaked_tokens_in_the_tree(self) -> None:
        import re
        pattern = re.compile(r"(ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{20,})", re.I)
        token_assign = re.compile(r"discord_token\s*=\s*['\"]?[A-Za-z0-9._-]{20,}", re.I)
        for path in ROOT.rglob("*"):
            if not path.is_file() or ".git/" in str(path) or path.suffix in {".pyc", ".luau"}:
                continue
            if path.name in {"luau", "luau-compile"}:
                continue
            try:
                text = path.read_text(errors="ignore")
            except OSError:
                continue
            if path.name in {"test_bot.py", ".env.example"}:   # patterns and a placeholder
                text = "\n".join(line for line in text.splitlines()
                                 if "pattern" not in line and "token_assign" not in line)
            if pattern.search(text) or token_assign.search(text):
                self.fail(f"a credential-looking string is in {path.relative_to(ROOT)}")


if __name__ == "__main__":
    unittest.main(verbosity=2)
