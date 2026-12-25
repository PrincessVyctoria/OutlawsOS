----------------------------------------------------------------------
-- Guild OS - What this release changed (EKO patch: the Now tab's update notice).
-- Each client sends its version and these notes in its check-in ("ekowho"), so a guildmate on an
-- older OutlawOS sees "OutlawOS x is out" on the Now tab and can read the changes. The notes go out on
-- every login, so keep them short (1500 characters at most, cut past that). Update them with each release.
----------------------------------------------------------------------
GuildOS.RELEASE_NOTES = {
    version = "2.42.01",
    text = [[- Right-click a crate pop-up to make it go away.
Christmas gift: log in on Christmas Day for 250 Marks and five Winter Veil crates (Shop > Inventory).
The Now tab puts what matters to your rank first. Leadership can click "Showing" to see it as any rank.
Much smaller: under 100 MB on disk instead of over 500. Delete your old OutlawOS folder before you put this one in, then fully restart WoW.
Officers: the weekly backup no longer freezes the game after login.
Smaller saved data. The cleanup window (Settings > Data and support) finds more old data, and opens by itself when a lot has gathered. Nothing goes unless you say so.
Faster login and smoother play: less loaded at login, officers no longer repeat each other, pop-ups wait for combat to end. New: /outlawos speed shows how your game ran each month.
- NEW: tell us what you enjoy in Settings > Profile. Much lighter with the window open. Polls that closed while you were away show their votes.
- Memory no longer climbs as you open pages. Fewer hitches too.
- Officers: your own numbers in Inner Circle > People > Officer Activity, and a meeting report ready to copy.
- NEW: leave a thank-you on a guildmate's card. See who still needs the Drakefire Amulet in Raids > Audit. Bounty Board claims fill themselves in.
- Lighter: OutlawOS waits during boss fights, slows down when your frames drop, and has a Low-Power Mode (Settings > Interface). Settings > Data can clean up old data.]],
}
