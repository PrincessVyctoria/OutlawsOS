----------------------------------------------------------------------
-- Guild OS - What this release changed (EKO patch: the Now tab's update notice).
-- Each client sends its version and these notes in its check-in ("ekowho"), so a guildmate on an
-- older OutlawOS sees "OutlawOS x is out" on the Now tab and can read the changes. The notes go out on
-- every login, so keep them short (1500 characters at most, cut past that). Update them with each release.
----------------------------------------------------------------------
GuildOS.RELEASE_NOTES = {
    version = "2.46.03",
    text = [[- Need staff? Type !officer or !recruiter and what you need in guild chat. It pings them on Discord.
- Fixed an error on My Toon with a page scene or card texture on.
- Much less sent and unpacked when somebody logs in, and less garbage from every message.
- It works best when everybody is on this version: please update.
- New for leadership: Staff Kit (/outlawos staff). How-tos, a first-week checklist, event numbers, gold and member history.
- The calendar warns when a new event overlaps another one.
- Fixed people showing twice on event sign-ups, and votes counting twice in polls.
- Discord names and rank roles can now follow your main and your rank in game.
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
- Times read the same on every page: server time and yours.]],
}
