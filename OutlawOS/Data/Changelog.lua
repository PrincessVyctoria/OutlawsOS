----------------------------------------------------------------------
-- Guild OS - What this release changed (EKO patch: the Now tab's update notice).
-- Each client sends its version and these notes in its check-in ("ekowho"), so a guildmate on an
-- older OutlawOS sees "OutlawOS x is out" on the Now tab and can read the changes. The notes go out on
-- every login, so keep them short (1500 characters at most, cut past that). Update them with each release.
----------------------------------------------------------------------
GuildOS.RELEASE_NOTES = {
    version = "2.45.00",
    text = [[- Discord names and rank roles can now follow your main and your rank in game.
- Bug reports are now posted in the Discord feedback channel, without your name.
- The bug icon is bigger and says "Report a Bug".
- Fixed bright green sides on the Snowballs and Gallery pages. Restart WoW fully after updating.
- Fixed bright green backgrounds on the login pop-up and the Ledger. Restart WoW fully after updating.
- Fixed bright green spots on the Challenges tab.
- Festive music stops before a dungeon loads, so the dungeon can play its own.
- Fixed an error that could show up near boss fights.
- Much lighter: Settings, waiting in the background and My Toon effects.
- Quiet in battlegrounds. Old events, polls and festivals are tidied away; results and attendance stay.
- Right-click closes pop-ups.
- Settings search jumps right to the switch.
- Times read the same on every page: server time and yours.
- Raid standby shows who sat out last time.
- Trials say what is still needed, like "Needs 1 more level".
- Mentors: a reminder after three quiet days with a mentee.
- Click your Marks balance to see the last five changes.
- A leaver's open requests and orders close by themselves.
- Right-click a crate pop-up to make it go away.
Christmas gift: log in on Christmas Day for 250 Marks and five Winter Veil crates (Shop > Inventory).
The Now tab puts what matters to your rank first. Leadership can click "Showing" to see it as any rank.]],
}
