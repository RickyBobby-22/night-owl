# Night Owl

A co-op heist game for one to four players. Pick a job at the hideout map, rob it your way, get back to the car.

![Nite Owl](docs/nite.png)

## Download and play (Windows)

1. Get `NightOwlLauncher.exe` from the [latest release](https://github.com/RickyBobby-22/night-owl/releases/latest) and put it in its own folder.
2. Run it. It downloads the game, checks the download and starts it. It looks for an update each time.

The launcher is not code-signed, so Windows may warn you about it. Choose More info, then Run anyway. If you would rather not use it, download `NightOwl-win64.zip`, unzip it and run `NightOwl.exe`. You will have to update that copy yourself.

## Controls

| Key | Does |
| --- | --- |
| WASD, Shift | Move, run. Running into a door slams it open |
| Mouse, right mouse | Aim and attack, steady aim. Pointing a gun at people makes them put their hands up |
| Q | Hold, flick, let go for the weapon wheel. Tap for the last weapon |
| E / F | Use what is in front of you / the other option |
| C, Space | Get low, dive. Space also vaults counters and goes through glass |
| V | Mask on or off |
| G, X, R | Throw what you are holding, put it down, reload |
| T / middle-click | Tag a person or spot for the crew |
| Tab | The plan for this job and the ways you have found |
| Esc, F11 | Menu, window |

Xbox controllers work automatically in twin-stick mode (left stick moves, right stick aims, triggers aim and fire, LB opens the weapon wheel) with matching button prompts.

## The places

- **Hideout.** The map picks a job. The gun wall sells weapons, supplies, permanent tools and gun finishes. The wardrobe and mask shelf expand your look, and you can repaint the getaway car. The range gives free ammo and has a reset switch and timer. Two boarded doors are kept for later rooms.
- **Nite Owl.** One clerk with a shotgun under the counter, and a safe in the back office. 20 ways to find.
- **Crown Pawn.** A buzzer door, two guards, alarmed cases and a vault. 23 ways to find.

If you die you lose that job's take and the supplies you brought. Banked money and bought weapons stay.

## Playing with friends

Everyone starts the game with the launcher, so you all have the same version. Keep Steam running.

1. **Host:** walk to the radio in the hideout, choose Call the crew, then Host on Steam. A lobby code is copied to your clipboard. Send it to your friend, and stay in the hideout until they arrive.
2. **Friend:** go to the radio, choose Join somebody, paste the code with Ctrl+V and join.
3. **Host:** pick a job at the map. Everyone travels together.

Have the game open before you accept a Steam invite. Steam lists it as Spacewar, its test app, so an invite cannot start Night Owl for you.

Without Steam, choose Host on this network and have friends join by IP address. That works on one home network or through a tool like Tailscale. It uses UDP port 7777.

Steam play has not been tested between two PCs yet. Local network play has been tested with two copies on one PC.

## For development

| Task | Command |
| --- | --- |
| Route tests and the two-process network check, about 20 s | `bash tools/check.sh` |
| Staged pictures on a hidden desktop | `bash tools/shots.sh 1920x1080` |
| Export the Windows build and test that build, about 50 s | `bash tools/release.sh` |
| Make the release files in `dist/release` | `bash tools/package.sh 2.1.0` |
| Build the launcher | `launcher\build_launcher.cmd` |
| Rebuild the art and maps | `python logo.py && python bake.py` in `tools/art` |

Every tuning number is in [defs.gd](defs.gd). Maps are in [tools/art/maps.py](tools/art/maps.py). Automated runs use a separate save and never start Steam.

Set `PY` to a Python with Pillow, numpy and scipy, or put it in `tools/local.env`. The scripts expect Godot 4.7.2 and the GodotSteam templates in `C:/Tools`. How the launcher checks downloads is in [SECURITY.md](SECURITY.md). Version 1 of the game is under the `v1.0.0` tag.
