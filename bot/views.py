"""Interactive views: the help menu and support links.

Every view is explicit about ``timeout``: a view that outlives its message is a
view whose buttons lie. Buttons that a user may not press answer with a short
private message instead of failing silently or acting on someone else's job.
"""
from __future__ import annotations

import discord

from . import ui

 
 
 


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
                "CatLog dumps an obfuscated script in a fake environment built to be as "
                "close to Roblox as possible. It replays the script to follow every branch, "
                "callback and event, not only the path that runs by default. The attached "
                "result is readable Luau, plus any original source it unpacked on the way.",
                fields=[
                    (".l", "Dump a script. Attach it, paste it in a code block, "
                           "reply `.l` to a message that has one, or paste a link — a whole "
                           "`loadstring(game:HttpGet(\"https://…\"))()` line works too.", False),
                    (".get", "Fetch the script behind a link and send it back exactly as it "
                             "was served, without running anything.", False),
                    (".detect", "Name the obfuscator used — nothing is executed.", False),
                    (".obf", "Obfuscate a script with the layered catmio obfuscator. "
                             "Add light / normal / max to pick a level.", False),
                    (".deobf", "Reverse a `.obf` loader exactly; nothing is executed.", False),
                    (".support", "Get the Catmio support server invite.", False),
                    (".links", "Every official link for this bot.", False),
                ],
                footer="Page 1/2 · use the buttons to switch")
        return ui.embed(
            "Getting help",
            "Something went wrong, or a script came out wrong?",
            fields=[
                ("Support", ui.link_lines({"Support server": self.links["Support server"]})
                 if "Support server" in self.links else "No support server configured.", False),
                ("Links", ui.link_lines({k: v for k, v in self.links.items()
                                         if k != "Support server"}) or "—", False),
                ("What to include", "The script you uploaded and a short description of "
                                    "what you expected to see.", False),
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


 
 
 


def support_embed(links: dict[str, str], *, status: str = "") -> discord.Embed:
    fields = []
    if status:
        fields.append(("Your last run", status, False))
    fields.append(("Support server", links.get("Support server", "not configured"), False))
    rest = {k: v for k, v in links.items() if k != "Support server"}
    if rest:
        fields.append(("Other links", ui.link_lines(rest), False))
    fields.append(("When you ask for help, include",
                   "the script you uploaded and a short description of what you expected.",
                   False))
    return ui.embed("CatLog support", "Here is how to reach a human.", fields=fields)
