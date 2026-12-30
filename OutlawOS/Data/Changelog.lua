----------------------------------------------------------------------
-- Guild OS - What this release changed (EKO patch: the Now tab's update notice).
-- Each client sends its version and these notes in its check-in ("ekowho"), so a guildmate on an
-- older OutlawOS sees "OutlawOS x is out" on the Now tab and can read the changes. The notes go out on
-- every login, so keep them short (1500 characters at most, cut past that). Update them with each release.
----------------------------------------------------------------------
GuildOS.RELEASE_NOTES = {
    version = "2.46.15",
    text = [[- New: raids made with /createraid in Discord join the calendar, and the reactions fill the sign-up.
- New: /petpreview opens a menu to look at the pet pop-ups (first pet, evolving, companion) without changing anything.
- Fixed: Marks from an officer took minutes to show up. Guild sync loses far fewer messages.
- Fixed: gifted crates that said "The crate did not open". Try them again, nothing was lost.
- Lighter guild bank sync: less memory garbage.
- New: drag your mascot anywhere on My Toon. Right-click it to put it back.
- Fixed: "No player named..." flooding your chat when somebody logs off.
- Need staff? Type !officer or !recruiter and what you need in guild chat. It pings them on Discord.
- New: our website, ekoutlaws.com, is on the Now page under the Discord link.
- Officers: Set Rank and Promote now move OutlawOS out of the way of the guild panel.
- Much less sent and unpacked when somebody logs in, and less garbage from every message.
- It works best when everybody is on this version: please update.
- New for leadership: Staff Kit (/outlawos staff). How-tos, a first-week checklist, event numbers, gold and member history.
- The calendar warns when a new event overlaps another one.
- Fixed people showing twice on event sign-ups, and votes counting twice in polls.
- Discord names and rank roles can now follow your main and your rank in game.
- The bug icon is bigger and says "Report a Bug".]],
}
