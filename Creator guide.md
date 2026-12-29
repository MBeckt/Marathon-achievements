# Local goals for your scenario

A small XML plug-in can give a total conversion its own checklist. The companion handles the events in a separate Lua state, so your campaign keeps its solo script and HUD. The PC stores the results. Each original trilogy campaign can report only its own goals to Steam.

## Make a goal pack

1. [Run the scenario](README.txt) with Marathon Achievements. Open **Ctrl+F8 → Scenario Goals**. Note the decimal **Map** number at the bottom. It identifies the whole map file. Level numbers in your rules start at **0**.
2. Copy the [example](Example/Plugin.xml) into a new folder called `Plugins\My Campaign Goals\` beside the launcher. Give the plug-in a unique name. Set `scenario id` to the exact ID in your scenario's MML. Use the map number in every challenge.
3. Restart the launcher and enter the scenario. **Scenario Goals** should now list your challenges. A matching list replaces the five defaults. Leaving the file in `Example` does nothing.
4. To distribute just the pack, zip the folder containing your `Plugin.xml`. Keep the folder name inside the ZIP. Players can put that ZIP beside `Marathon Achievements.zip` in the portable `Plugins` directory. The companion and your scenario are still required.

```xml
<plugin name="Waystation goals" version="1.0" minimum_version="20260930">
  <scenario id="Waystation 1.0"/>
  <challenge map="123456789" id="relay" event="terminal"
             level="0" label="Read the relay on deck one"/>
  <challenge map="123456789" id="patrol" event="kills"
             target="8" label="Defeat eight enemies on one deck"/>
</plugin>
```

| Event | Condition |
| --- | --- |
| `enter` | Enter a specific level. Requires `level`. Loading a save there does not count. |
| `terminal` | Open a terminal as the local player. Every terminal on the specified level qualifies. |
| `kills` | Defeat at least `target` hostile monsters as the local player on a single level. Friendly and environmental kills are excluded. |
| `air` | Spend `target` consecutive seconds above the floor. Landing, teleporting, death or loading breaks the count. |
| `complete` | Leave a completed level alive. |
| `clean` | Leave a completed level alive without taking damage. A mid-level restore needs a previously tracked, unbroken damage record. |

Use a unique lowercase `id` with 1–32 ASCII letters, digits, underscores or hyphens. Keep the `label` short, at most 42 bytes. For predictable display in the stock font, use plain ASCII. Escape XML special characters. A level is optional except for `enter`. Omit it to match any deck. The target defaults to 1. Only `air` and `kills` accept higher targets, up to 9,999. A map number of zero is reserved for the bundled fallback list.

The game displays up to ten unique IDs from the enabled packs for the current map. The first valid entry for each ID wins. Keep a single list for each campaign. If the defaults remain visible, check the scenario ID, map number and plug-in selection. Large conversions may assign unusual monster classes or replace the standard completion event. Test the conditions you use in your campaign.

## Saves and scores

Scores are keyed by scenario ID, map number, goal ID, event, level and target. You can rename a label without wiping the result. A new map checksum or a changed target starts separate progress. Save files can carry a deck's kill count and damage record. Old saves without those counters start counting new kills on load. They must enter a fresh deck for a clean clear. Switching local goals off and on during play restarts observation.

The companion uses the active scenario's preferences name. The original Classic Marathon defaults are `%LOCALAPPDATA%\AlephOne\Marathon Preferences - Campaign Goals.xml` for scores and toggles and `Marathon Preferences - Achievements` for the companion's settings. Standard preferences supply initial settings on first use. Keep the original mod and its assets available when loading a mod-specific save.

## What runs where

The [original engine](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Lua/lua_script.cpp#L2034-L2054) normally suppresses its achievement state for a solo script. The companion loads the portable data plug-in in addition to the normal scenario plug-ins. It uses [Aleph One's campaign rules](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Misc/m1_achievements.lua) for Marathon, [Marathon 2](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Misc/m2_achievements.lua) and [Infinity](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Misc/inf_achievements.lua), and [local rules](scenario.lua) for other scenarios. The custom state has no Steam submission function. An XML pack cannot assign Steam IDs.

For a Steam launch the helper makes a per-session directory in `%LOCALAPPDATA%\Marathon Achievements\Sessions`. It places copies of the user's installed launcher and Steam library next to the companion engine, waits for the game and cleans up its three files on normal exit. The original game files and Steam settings stay in place. The package includes no game data or Steam SDK.

## Rebuilding the Windows binaries

This is a modified [Aleph One 1.11.1](https://github.com/Aleph-One-Marathon/alephone/releases/tag/release-20260930) build, based on commit `fc4c274359088614b58c91af5daa541504cb50cf`. The changes are dated 30 December 2026. The [full modified sources](Engine/Engine-source.zip) are supplied under the [GNU GPL](LICENSE), version 3 or later, without warranty. See [credits](AUTHORS) and [third-party notices](Engine/Dependency-licenses.zip).

Use a short, new working directory, PowerShell 7.2+, Visual Studio 2022 with Desktop development with C++, vcpkg and Windows .NET Framework 4.x. Run from the extracted Windows release folder. From a Git checkout use the same commands without the Source directory prefix. These commands create a separate pair of binaries.

```powershell
$build = Join-Path $env:TEMP ("MA-" + [guid]::NewGuid().ToString("N").Substring(0,6))
New-Item -ItemType Directory -Path $build
pwsh -File .\Source\BuildLauncher.ps1 -OutputPath "$build\Marathon Achievements.exe"
pwsh -File .\Source\Build.ps1 -Dependencies "$build\deps" -OutputPath "$build\Engine\Marathon Goals.exe"
Copy-Item .\Plugins -Destination "$build\Plugins" -Recurse
```

The engine script expands the supplied archive and builds static x64 dependencies. Pass `-Vcpkg` with its executable path if needed. To reuse matching dependencies, pass their directory, an existing `-EnginePath` and `-Patched -SkipDependencies`. The [XML plug-in](Plugin/Plugin.xml) defines the fallback challenges. The copy of scenario.lua in a release is a reference. The active Lua code is compiled into `Source_Files/Misc/achievements.cpp` inside the engine archive. Changes to that code require rebuilding the engine. Editing only a goal pack requires a restart.

Run `lua Source/tests/scenario_test.lua` in the extracted release or `lua tests/scenario_test.lua` in a checkout with Lua 5.3 or later for the local challenges. See [Verification.md](Verification.md) for coverage and limits.
