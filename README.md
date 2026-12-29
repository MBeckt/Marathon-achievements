# Marathon Achievements · Trilogy edition

**One Windows x64 download for all three Classic Marathon games on Steam.** Play a solo mod with its own HUD and let the game's original achievement rules follow your progress. The launcher detects which game you started.

![The launcher and its copy button](docs/Launcher.png)

## Start playing

1. Download **Marathon Achievements 2.0 Windows.zip** from Releases. You can also use **Code → Download ZIP** in this repository. Extract the **entire** archive somewhere you want to keep it.
2. Open **Marathon Achievements.exe** and click **Copy Steam launch option**.
3. Right-click a game in your Steam Library. In **Properties → General → Launch Options** save any existing text and paste the line. Repeat with the **same line** for the other games.
4. Press **Play** in Steam. Go to **Preferences → Achievements**, turn on **Steam achievements** and select **Apply**. Do this once per game.
5. Start or load a game. Press **Ctrl + F8 → Campaign Goals** to see progress. To remove the helper, restore the old Launch Options text or clear it.

The inner plug-in ZIP stays zipped in `Plugins`. It runs with the included Aleph One build. Copying it into the regular Steam plug-in folder alone cannot enable achievements. If you already use Brutal Aleph for the first game, keep its own launcher for that game.

## What counts on an old save?

| Campaign | Original goals | Examples that can still count without a recorded start |
| --- | ---: | --- |
| [Marathon](https://store.steampowered.com/app/2398450/) | 12 | Read the hidden log, finish a Hulk with a fist or stay airborne for seven seconds. |
| [Marathon 2](https://store.steampowered.com/app/2398490/) | 12 | Read the S'pht message, find the secret on We're Everywhere or defeat the Hunter with a fusion blast. |
| [Marathon Infinity](https://store.steampowered.com/app/2398520/) | 13 | Carry the shotgun and SMG in Poor Yorick, cycle the two doors or read the seven logs in Eat the Path. |

Enable tracking **before loading** to use the history inside the save. You can also join mid-level to track new events. Campaign endings need the recorded starting level. Total Carnage needs the recorded minimum difficulty. Infinity’s Vidmaster route also recognises the dedicated challenge start. Challenges that need a whole level may require re-entering it.

Loading a save inside a secret or during a teleport doesn't count as finding it. Leave and enter again with tracking on. If Aleph One warns that the save’s original map is missing, restore that map and reopen the save before pursuing campaign goals. Saving again or reverting keeps the original map requirement.

![A campaign board with independent PC and Steam columns](docs/Board.png)

**+** means earned, **–** missing, **x** restricted on this run and **?** unknown. Steam and local medals start off. Only a new qualifying event from the original campaign rules can report to Steam. Medals on your PC never transfer. See [the test report](Verification.md) for coverage and limitations.

## Custom campaigns

Choose **Scenario folder** in the launcher to play a total conversion with local challenges. Five built-in challenges work out of the box. Authors can [write a small XML goal pack](Creator%20guide.md) without replacing their solo script or HUD. No Steam goal is assigned to a custom map.

The name of each game’s preference file is followed by ` - Campaign Goals.xml` for its campaign. Custom scenarios use ` - Scenario Goals.xml`. A conversion that reuses the base game’s preference name still keeps its medals separate.

## What's in the box?

This unofficial companion uses the installed game's launcher, library and campaign. It keeps separate preferences and uses a private session directory that it removes on normal exit. It has no account login, Steam settings editor or background service. It targets single-player Windows installations. Steam Deck, macOS and Linux are untested.

[Quick guide and removal](README.txt) · [Build and test](BUILD.md) · [Engine source](Engine/Engine-source.zip) · [Credits](AUTHORS) · [GNU GPL](LICENSE) · [Dependency notices](Engine/Dependency-licenses.zip)

Based on [Aleph One 1.11.1](https://github.com/Aleph-One-Marathon/alephone/releases/tag/release-20260930). The campaign event conditions come from the original [Marathon](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Misc/m1_achievements.lua), [Durandal](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Misc/m2_achievements.lua) and [Infinity](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Misc/inf_achievements.lua) scripts. This project has no affiliation with Bungie, Valve or the Aleph One developers.
