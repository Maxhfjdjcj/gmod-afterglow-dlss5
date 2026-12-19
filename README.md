# GMod Afterglow · DLSS 5 & RTX

**Install path tracing and experimental DLSS 5 Neural Rendering for Garry’s Mod.** Switch back to classic Source graphics when you want to play without the extra rendering load.

[**Download GMod-Afterglow.exe**](https://github.com/Maxhfjdjcj/gmod-afterglow-dlss5/releases/latest/download/GMod-Afterglow.exe) · [Русская инструкция](README.ru.md) · [Download sources](#download-sources)

## In-game comparison

| DLSS 5 on · current settings | DLSS off |
| :---: | :---: |
| [![Scene with DLSS 5 enabled](screenshots/dlss5-on.png)](screenshots/dlss5-on.png) | [![Same scene with DLSS disabled](screenshots/dlss-off.png)](screenshots/dlss-off.png) |

Click either screenshot to open the original (2559 × 1439). Compare the shadow on the concrete, the wall colors and the reflections on the water. The camera angles differ slightly, and the shots do not isolate DLSS 5 from other graphics settings.

## System requirements

| Component | RTX installation |
| --- | --- |
| OS and launcher | Windows x64, .NET Framework 4.8, Windows PowerShell 5.1 and `curl.exe` |
| GPU | This build targets GeForce RTX 50 with an [NGX Neural Rendering](https://github.com/wilsjo2/OptiScaler-DLSSNR-PreSR-Multipass/blob/v0.10.3.3/INSTALL-DLSSNR.md) capable driver. Earlier GPU generations are unverified. |
| Game | Steam, Garry’s Mod x64 on the [default branch](https://github.com/sambow23/SourcePT#garrys-mod-installation-instructions), write access to the game folder |
| Network and storage | About 1.83 GB of downloads in the local app data cache and 2.87 GB in the game folder. Allow 6 GB free if both share a drive, in addition to the game and add-ons. |

**Example system:** GeForce RTX 5070 Ti with 16 GB VRAM, 32 GB RAM, 2560 × 1440 game resolution. Minimum CPU and RAM requirements have not been established.

Use only in local single-player. Avoid anti-cheat servers with graphics mods active. Run clean GMod once and close it before installation. Setup stops if it detects conflicting graphics mods.

## Launcher

![GMod Afterglow launcher with an example Steam folder](launcher/preview.png)

Open the standalone launcher, check the detected game folder, select **RTX** and confirm the installation. Keep the executable to switch graphics modes later. The green label shows the active mode on disk. Select the other card and click **Switch** to apply it, then **Play GMod** to launch Steam. Close GMod before changing modes.

The app includes English and Russian, download progress and a **Details** log. The EXE is unsigned. Compare its SHA-256 with the release notes or build from source with Windows PowerShell using `launcher\Build.ps1`. The app stops if the pinned SourcePT nightly has changed. Only the manual ZIP workflow offers a separate opt-in for a newer nightly.

[Alternative ZIP installer](https://github.com/Maxhfjdjcj/gmod-afterglow-dlss5/releases/latest/download/GMod-Afterglow.zip)

## ZIP installation

1. Extract the **whole ZIP** to a separate folder and double-click **Install.cmd**.
2. Check the detected folder, then type **Y** and press Enter. If Steam detection fails, paste the path containing gmod_win64.exe.
3. Wait for verification and installation. The setup downloads about 1.83 GB and keeps a cache in `%LOCALAPPDATA%\GModAfterglow\Downloads`. You can remove this cache after setup.
4. Open **GarrysMod → Afterglow → Play.url**. Steam may ask you to confirm the launch option `-nod3d9ex`. In OpenRemix check that path tracing and DLSS Ray Reconstruction are active. Open OptiScaler with **Insert** to check Neural Rendering. An enabled setting alone does not confirm that the GPU ran the model.

The installer stages files locally, checks the original renderer’s Facepunch signature and preserves it as shaderapidx9_orig.dll. It stops on a conflicting installation. If an existing setup is detected, keep it and use the switcher only if your build matches. Never delete an unknown DLL to get past a check.

## Switch modes

Close the game first. Use the scripts inside **GarrysMod → Afterglow**.

| Launcher | Result |
| --- | --- |
| **GMod-Classic.cmd** | Restores the original renderer and disables the OptiScaler loader. Start normally in Steam. |
| **GMod-RTX.cmd** | Re-enables the installed graphics stack. Start via Play.url. |

Keep the .remix-off and .optiscaler-off files in Classic mode. They are needed to switch back. New installations use SHA-256 values recorded in Afterglow/installed.json. The standalone switcher also recognizes the original legacy build pinned in Switch.ps1. An update that changes a tracked DLL stops switching until the installation is checked.

## Profiles

Setup selects **Max-Base** without frame generation. For comparison select **Max-FG2** in the OpenRemix Profiles panel to request 2× frame generation. Both request DLSS Performance, Ray Reconstruction, one sample, two bounces and low latency. The installer merges [NR settings](profiles/OptiScaler.example.ini) into the upstream INI and selects the optimized preset.

## Download sources

| Package | Files installed |
| --- | --- |
| [SourcePT nightly bundle](https://github.com/sambow23/SourcePT/releases/tag/nightly-bundle) | x64 renderer and bundled OpenRemix runtime |
| [OptiScaler NR v0.10.3.3](https://github.com/wilsjo2/OptiScaler-DLSSNR-PreSR-Multipass/releases/tag/v0.10.3.3) | OptiScaler.dll as winmm.dll, INI and support folder |
| [Third-party WoW sidecar archive v0.7.0](https://github.com/xilla420/dlss5-wow-sidecar/releases/tag/v0.7.0) | Only [NVIDIA-signed nvngx_dlssnr.dll 310.9.16](https://github.com/xilla420/dlss5-wow-sidecar/blob/main/docs/VERIFYING.md). No WoW code is installed or run. |

Archive digests are in [Install.ps1](Install.ps1). If the nightly changes, the installer displays the new upstream digest and requires separate consent. The NR DLL must also match its pinned hash and a valid NVIDIA signature. No vendor binaries are distributed in this repository. See [OptiScaler NR requirements](https://github.com/wilsjo2/OptiScaler-DLSSNR-PreSR-Multipass/blob/v0.10.3.3/INSTALL-DLSSNR.md).

## Optional texture scrolling

The [client-side Lua add-on](optional/remix_track_uv/) is excluded from automatic installation. To try it, copy remix_track_uv to garrysmod/addons and restart. Use remix_track_status for counters or remix_track_uv 0 to stop writes for the session. Remove the folder and restart to uninstall.

This is an independent community project. Installation checks cover files, not gameplay. In-game feature activation, FPS, latency and the visual effect of the add-on remain unverified.
