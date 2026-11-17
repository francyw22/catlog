"""Interactive views: the result panel, the help menu and the support ticket.

Every view is explicit about ``timeout``: a view that outlives its message is a
view whose buttons lie. Buttons that a user may not press answer with a short
private message instead of failing silently or acting on someone else's job.
"""
from __future__ import annotations

import discord

from . import ui

# ---------------------------------------------------------------------------
# Result panel
# ---------------------------------------------------------------------------


class ResultView(discord.ui.View):
    """Buttons under a finished job: download again, show details, ask for help."""

    def __init__(self, *, owner_id: int, result_bytes: bytes, output_name: str,
                 status: str, seconds: float, links: dict[str, str]) -> None:
        super().__init__(timeout=900)
        self.owner_id = owner_id
        self.result_bytes = result_bytes
        self.output_name = output_name
        self.status = status
        self.seconds = seconds
        self.links = links

    async def interaction_check(self, interaction: discord.Interaction) -> bool:
        if interaction.user.id != self.owner_id:
            await interaction.response.send_message(
                "That panel belongs to another job. Run `.l` yourself to get your own.",
                ephemeral=True)
            return False
        return True

    @discord.ui.button(label="Download again", style=discord.ButtonStyle.primary, emoji="📄")
    async def download(self, interaction: discord.Interaction, _: discord.ui.Button) -> None:
        await interaction.response.send_message(
            file=discord.File(fp=_bytes_io(self.result_bytes), filename=self.output_name),
            ephemeral=True)

    @discord.ui.button(label="Details", style=discord.ButtonStyle.secondary, emoji="🔎")
    async def details(self, interaction: discord.Interaction, _: discord.ui.Button) -> None:
        await interaction.response.send_message(
            embed=ui.embed(
                "Job details",
                "What CatLog did with your file.",
                fields=[
                    ("Run status", self.status or "unknown", False),
                    ("Time", ui.human_seconds(self.seconds), True),
                    ("Output size", ui.human_bytes(len(self.result_bytes)), True),
                    ("Links", ui.link_lines(self.links) or "—", False),
                ]),
            ephemeral=True)

    @discord.ui.button(label="Get support", style=discord.ButtonStyle.success, emoji="🛟")
    async def support(self, interaction: discord.Interaction, _: discord.ui.Button) -> None:
        await interaction.response.send_message(
            embed=support_embed(self.links, status=self.status), ephemeral=True)


# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------


class HelpView(discord.ui.View):
    """Two pages: what the bot does, and how to get help."""

    def __init__(self, *, prefix_hint: str, links: dict[str, str]) -> None:
        super().__init__(timeout=300)
        self.prefix_hint = prefix_hint
        self.links = links
        self.page = 0

    def page_embed(self) -> discord.Embed:
        if self.page == 0:
            return ui.embed(
                "CatLog — what this bot does",
                "Upload an obfuscated Roblox script and CatLog runs it once inside a fake "
                "Roblox/executor, then writes back everything the script actually did.",
                fields=[
                    (".l", "Attach a `.lua`, `.luau`, `.txt` or `.zip` and it runs CatLog on it. "
                                   "A zip comes back as the result **plus** the other files inside it, "
                                   "so you never need to unzip anything yourself.", False),
                    (".detect", "Only identify the obfuscator family — nothing is executed.", False),
                    (".info", "The engine, its limits and what each output really is.", False),
                    (".support", "Open a private ticket with a link you can share.", False),
                    (".links", "Every official link for this bot.", False),
                    ("Honest note", "A run trace is **not** the original source: only the "
                                    "branches that executed appear. Output files say so in their header.", False),
                ],
                footer="Page 1/2 · use the buttons to switch")
        return ui.embed(
            "Getting help",
            "Something went wrong, or you want to report a family that CatLog cannot read yet?",
            fields=[
                ("Support", ui.link_lines({"Support server": self.links["Support server"]})
                 if "Support server" in self.links else "No support server configured.", False),
                ("Links", ui.link_lines({k: v for k, v in self.links.items()
                                         if k != "Support server"}) or "—", False),
                ("What to include", "The file (or its hash), the run status line shown under "
                                    "your result, and what you expected to see.", False),
            ],
            footer="Page 2/2 · use the buttons to switch")

    @discord.ui.button(label="What it does", style=discord.ButtonStyle.primary)
    async def first(self, interaction: discord.Interaction, _: discord.ui.Button) -> None:
        self.page = 0
        await interaction.response.edit_message(embed=self.page_embed(), view=self)

    @discord.ui.button(label="Get help", style=discord.ButtonStyle.secondary)
    async def second(self, interaction: discord.Interaction, _: discord.ui.Button) -> None:
        self.page = 1
        await interaction.response.edit_message(embed=self.page_embed(), view=self)


# ---------------------------------------------------------------------------
# Support
# ---------------------------------------------------------------------------


def support_embed(links: dict[str, str], *, status: str = "") -> discord.Embed:
    fields = []
    if status:
        fields.append(("Your last run", status, False))
    fields.append(("Support server", links.get("Support server", "not configured"), False))
    rest = {k: v for k, v in links.items() if k != "Support server"}
    if rest:
        fields.append(("Other links", ui.link_lines(rest), False))
    fields.append(("When you ask for help, include",
                   "the file or its SHA-256, the run status line, and the family you expected.", False))
    return ui.embed("CatLog support", "Here is how to reach a human.", fields=fields)


class SupportModal(discord.ui.Modal, title="CatLog support request"):
    summary = discord.ui.TextInput(
        label="What happened?",
        style=discord.TextStyle.paragraph,
        max_length=900,
        placeholder="e.g. MoonVeil sample returns an unreadable trace")
    details = discord.ui.TextInput(
        label="Anything else? (optional)",
        style=discord.TextStyle.paragraph,
        required=False,
        max_length=900,
        placeholder="family, expected result, link to the file")

    def __init__(self, links: dict[str, str], status: str) -> None:
        super().__init__()
        self.links = links
        self.status = status

    async def on_submit(self, interaction: discord.Interaction) -> None:
        ticket = (
            f"**Support request from {interaction.user}** (`{interaction.user.id}`)\n"
            f"**Last run status:** {self.status or 'no run in this session'}\n\n"
            f"**What happened**\n{self.summary.value}\n\n"
            f"**Extra**\n{self.details.value or '—'}\n"
        )
        await interaction.response.send_message(
            embed=ui.embed(
                "Ticket ready",
                "Your report is formatted below. Copy it into the support server — this keeps "
                "your file private instead of posting it in a public channel.",
                fields=[("Your ticket", ui.clip(ticket, 1000), False),
                        ("Support server", self.links.get("Support server", "not configured"), False)],
                colour=ui.OK),
            ephemeral=True)


def _bytes_io(data: bytes):
    import io
    return io.BytesIO(data)
