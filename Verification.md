# Verification · Marathon Achievements 2.0

Built for Windows x64 from the [Aleph One release-20260930 source](https://github.com/Aleph-One-Marathon/alephone/tree/fc4c274359088614b58c91af5daa541504cb50cf). The Windows archive carries a SHA256SUMS.txt file and the corresponding engine sources. No scenarios, save files or Steam libraries are included.

## Tested here

| Check | Result |
| --- | --- |
| [Campaign rules](tests/rules.lua) | All 37 event keys exercised across 103 cases using the engine's own Lua interpreter. Includes old saves, missing start or difficulty, nonqualifying events, interrupted tracking, challenge starts, cumulative counters, duplicate keys and replay rejection. |
| [Campaign policy](tests/policy.cpp) | 2,479 assertions across the three game identities, map variants, physics, solo state, opt-in, status and duplicate-event handling. |
| [Local challenges](tests/scenario_test.lua) | 25 cases covering level changes, missing counters, damage, continuous airtime and interrupted observation. |
| [Launcher](tests/launcher.cs) | 40 checks including the first game's installed launcher, all three sibling file layouts, argument quoting, missing context, mismatched IDs, ambiguous directories and cleanup. The sequel layout tests use empty filename fixtures. |
| Actual engine | Loaded each original scenario with a separate test solo script and HUD. Both remained active. Neither exposed a Steam goal setter. Checked all three goal boards at 1280×720 and 640×480. |
| Durandal and Infinity | Offline level transfers using the upstream version-matched scenarios. A test script visited the secret in We're Everywhere and obtained the shotgun and SMG in Poor Yorick. Each updated only its own local medal record. |
| Original Marathon | A private copy of an older Couch Fishing save loaded through the installed launcher. A test build with Steam writes removed saw a new seven-second flight qualify. Start-dependent goals remained restricted. |
| Missing parent map | A disposable Arrival save earned the local flight medal. Changing only its parent map reference to a missing scenario blocked that medal. A second save retained the missing reference and stayed blocked through a death and Revert. |
| Shared preference name | A custom scenario sharing the first game’s preference name earned a local flight challenge without changing the campaign’s medal file. |

## Portable ZIP

A clean extraction in a path containing spaces, brackets, an ampersand and an accented letter loaded all three scenarios with independent local medals. The engine and launcher rebuilt from the release files. The four automated suites passed again against the extracted sources. Steam's local installations supplied no files to the ZIP.

## Limits

Only the first game was installed in Steam on the test machine. Durandal and Infinity used matching Aleph One scenario data in private test directories. No live Steam award was requested on any account. The read-only launcher test used a build in which achievement and stats writes were removed, with an abort guard in the child transport. Steam confirmation and the two sequel Steam launches remain unverified. The supplied release contains the normal opt-in path.

Campaign conditions follow the upstream scripts with conservative save checks. A mod that removes a required enemy or changes a switch can prevent a goal. A custom campaign can have its own local checklist. The original game's goals are unavailable on that checklist.

To repeat the automated cases use [Run.ps1](tests/Run.ps1) with the matching patched source tree. No Steam account is needed.
