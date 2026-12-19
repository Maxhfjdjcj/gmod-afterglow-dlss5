# GMod Afterglow · DLSS 5 & RTX

**Switch Garry’s Mod between classic Source graphics and an existing OpenRemix + OptiScaler setup.** Includes two ray-tracing profiles and a DLSS 5 Neural Rendering tuning example for Windows x64.

[Русская инструкция](README.ru.md) · [Graphics profiles](profiles/) · [Experimental add-on](optional/)

| Want to play with… | Run with GMod closed | What changes |
| --- | --- | --- |
| Classic Source graphics | **GMod-Classic.cmd** | Restores the original Facepunch renderer and parks the OptiScaler loader |
| Ray tracing and DLSS 5 | **GMod-RTX.cmd** | Restores your installed OpenRemix proxy and OptiScaler loader |

## Quick start

1. Check [compatibility](#compatibility). This project contains scripts and settings only. Install the matching game and graphics mods separately.
2. Download **Code → Download ZIP** and extract the whole folder. Keep the two launchers together with Switch.ps1.
3. Close Garry’s Mod. Run the launcher for the mode you want. If prompted, paste the path to the folder containing gmod_win64.exe. Placing the project folder directly inside GarrysMod skips the prompt.
4. Wait for the ready message, then launch the 64-bit game from Steam. To switch back, close the game and run the other launcher.

## Graphics profiles

Copy the two .conf files in [profiles](profiles/) into GarrysMod/openremix/profiles. Select one in the OpenRemix Profiles panel. Back up files with matching names first.

| Profile | Frame generation | Intended use |
| --- | --- | --- |
| Max-Base | Off | Check real frame rate and input response |
| Max-FG2 | 2× requested | Compare motion smoothness with the same rendering settings |

Both profiles request DLSS Performance, Ray Reconstruction, one sample, two bounces and low latency. The separate [OptiScaler example](profiles/OptiScaler.example.ini) targets builds with a DlssNr section. Back up OptiScaler.ini, then merge only the listed keys into that section. Keep the rest of your configuration. DLSS 5 Neural Rendering requires a compatible runtime. The switcher does not verify active features or guarantee a frame rate.

## Compatibility

Windows x64, Windows PowerShell 5.1 and the exact binary revisions pinned by SHA-256 in [Switch.ps1](Switch.ps1). The expected RTX layout is:

    GarrysMod/
      gmod_win64.exe
      winmm.dll                       OptiScaler loader
      bin/win64/shaderapidx9.dll      OpenRemix proxy
      bin/win64/shaderapidx9_orig.dll original Facepunch renderer

Classic mode preserves the proxy as shaderapidx9.dll.remix-off and the loader as winmm.dll.optiscaler-off beside their original paths. Keep these files. If the check fails after an update, stop and verify your installation before changing anything. Do not bypass the checks. The switcher does not install mod binaries, change Steam launch options or modify Workshop content.

## Experimental texture scrolling

The optional [client-side Lua add-on](optional/remix_track_uv/) forwards animated texture offsets to material matrices for simfphys tracks. Copy remix_track_uv to garrysmod/addons and restart. Use remix_track_status in the console to inspect updates, or remix_track_uv 0 to stop writes for the session. Remove the folder and restart to uninstall. Visual results in OpenRemix remain unverified.

## Test coverage

Both mode transitions and repeat selections were exercised on local copies of the matching files. No in-game FPS, latency or visual improvement is claimed. Independent community project. No game files, NVIDIA models or third-party DLLs are distributed.
