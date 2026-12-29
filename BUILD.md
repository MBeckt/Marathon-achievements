# Build and test

The repository includes the Windows binaries so players can extract a source ZIP and start playing. Keep a second, short working path for building Aleph One. Older Visual Studio projects have path length limits.

## Tools

- Windows x64, Visual Studio 2022 Desktop development with C++ and .NET Framework 4.x.
- PowerShell 7.2 or later, Python 3.10 or later, Git and vcpkg. Set `VCPKG_ROOT` or put vcpkg on PATH.
- For tests, Clang and Clang++ on PATH, with the Windows C++ toolchain.

## Build a release with local edits

Run in the repository root. The script checks the engine commit and rejects an already modified input checkout. Pick a new temporary folder for each clean build.

```powershell
$work = Join-Path $env:TEMP ('ma-' + [guid]::NewGuid().ToString('N').Substring(0,6))
$src = Join-Path $work 'engine'
$deps = Join-Path $work 'deps'
git clone --depth 1 --branch release-20260930 https://github.com/Aleph-One-Marathon/alephone.git $src
pwsh -File .\Build.ps1 -EnginePath $src -Dependencies $deps
pwsh -File .\BuildLauncher.ps1
py Release.py --engine $src --deps $deps --plugin
pwsh -File .\tests\Run.ps1 -EnginePath $src
py Release.py
```

The last command writes the portable archive under `dist`. The `--plugin` switch regenerates the small data plug-in. The paired engine and dependency arguments also refresh the corresponding source and licence archives. Check the [verification report](Verification.md) before publishing a different build.

To rebuild **exactly the supplied source tree**, omit `-EnginePath` and point `-Dependencies` at a new directory. This expands `Engine/Engine-source.zip` directly. To rebuild an already patched tree, pass `-EnginePath`, `-Patched` and the same dependency path. Add `-SkipDependencies` to reuse its libraries.

## Tests

The test command compiles a C++ policy fixture and a host for the actual Lua rules. It exercises all 37 events, partial saves, campaign transfers, disabled tracking and local scenario goals. Add `-GamePath` followed by an installed Classic Marathon game directory for the launcher checks. The latter compare session file contents, test automatic selection for all three games with empty filename fixtures and delete their own private staging files. The tests never start Steam or launch the game.

## Design

- [Launch.cs](Launch.cs) and [MarathonSession.cs](MarathonSession.cs) accept the original Steam command. They compare Steam's app context with the installed executable, map and shapes. The engine verifies Steam's reported install directory, the scenario ID and selected map. The launcher does not edit Steam.
- [catalog.hpp](catalog.hpp) contains the three separate lists and the same map and physics checks as the [upstream selector](https://github.com/Aleph-One-Marathon/alephone/blob/release-20260930/Source_Files/Misc/achievements.cpp). Reused keys are looked up only in the active campaign.
- [apply.py](apply.py) and [bridge.py](bridge.py) patch the pinned source. [history.lua](history.lua) handles saves. [observe.lua](observe.lua) guards the stock callbacks. No general-purpose goal setter is exported to the player's solo script or HUD.
- [scenario.lua](scenario.lua) loads for custom games, with local-only events. A [challenge pack](Creator%20guide.md) can add a checklist for a particular scenario.
- Steam tracking defaults off per game. The menu's status and totals come from actual replies. No secret, level or completion is inferred from an old profile or a PC medal.
