# Night Owl

**Night Owl** is a 1–4 player co-op top-down pixel-art heist sandbox built in Godot 4.7 with **Steam Spacewar (AppID 480)** P2P multiplayer and direct LAN/IP co-op.

![Night Owl Storefront](shots/05_nite_owl_hero.png)

## Quick Start (Windows)

### Option 1: Auto-Updating Launcher (Recommended)
1. Download `NightOwlLauncher.exe` from the [Latest Release](https://github.com/RickyBobby-22/night-owl/releases/latest).
2. Place it in any folder (e.g. `C:\Games\NightOwl\`) and run it.
3. The launcher verifies the latest release's SHA-256 digest against `manifest.json` and `SHA256SUMS.txt`, extracts safely into `app\`, and launches `NightOwl.exe`.
4. Future launches automatically pull verified updates without touching your saves.

### Option 2: Portable Zip
1. Download `NightOwl-win64.zip` and `SHA256SUMS.txt` from the [Latest Release](https://github.com/RickyBobby-22/night-owl/releases/latest).
2. Verify the checksum: `certutil -hashfile NightOwl-win64.zip SHA256`.
3. Extract and run `NightOwl.exe` (keep `NightOwl.pck`, `steam_api64.dll`, and `steam_appid.txt` in the same folder).

## Co-op Multiplayer (1–4 Players)

- **Steam Spacewar (AppID 480):** Have Steam running in the background. Press `ESC` -> **Host Steam Co-op** to create a lobby (lobby code is copied to your clipboard automatically, or invite Steam friends from the in-game Phone -> Crew tab). Friends click **Join Steam Lobby**.
- **Direct LAN / IP (`:7777`):** Works without Steam over LAN, ZeroTier, or Tailscale. Press `ESC` -> **Host Direct LAN/IP** or **Join Direct IP**.
- **Solo:** Play solo anytime with **Dee**, your AI lookout & getaway driver. When a real friend joins, Dee steps aside seamlessly.

## The Block (5 Enterable Locations)

1. **Crew Safehouse Garage (West):** Bank haul mid-session at the Stash Locker, change outfits at the Wardrobe, buy permanent upgrades at the Gear Workbench, or take the Cargo Van.
2. **Apt 2B:** Quiet residential burglary (resident watching TV, painting, laptop, jewellery box, cash stash, smashable front window & locked alley door).
3. **Quick-Fix Repair Kiosk:** Cash box, electronics, and a receipt containing the Nite Owl safe keypad code; tech takes smoke breaks in the yard.
4. **Nite Owl Convenience Store & Street ATM:** Cash register, 5 backlit coolers, backroom safe, 2 CCTV cameras + tape recorder, exterior breaker panel, delivery van routine, and ram-able street ATM.
5. **Crown Pawn & Jewels (East):** 4 locked glass jewellery display cases (pick quietly for full value or smash loud), armored counter, patrolling armed security guard, back office vault safe, block blueprints, 2 cameras + recorder, and independent exterior breaker.

![Crown Pawn & Parking Lot](shots/02_crown_pawn.png)
![Garage, Apt 2B & Kiosk](shots/03_garage_and_apt2b.png)
![Shared Crew Tactical Map](shots/04_full_block_map.png)

## Controls

| Key | Action |
| --- | --- |
| `WASD` / Arrows | Walk or Drive |
| `Shift` / `C` (or `Ctrl`) | Sprint / Sneak (reveals nearby NPC sight cones) |
| `1`–`6` / Scroll | Hands (Shove), Bat, Pistol, Smoke Grenade, Signal Jammer, Shotgun |
| `Left Click` | Use weapon / gadget / throw smoke |
| `Right Click` | Peek camera ahead |
| `R` | Reload pistol / shotgun |
| `E` | Interact / Open door / Revive downed teammate (hold for locks & safes) |
| `F` | Secondary action (swap outfit, lift safe, car horn) |
| `G` | Toss coin distraction |
| `Q` | Toggle bandana mask |
| `P` | Crew Phone (Messages, Crew/Steam Invite, Fixer Supplies & Upgrades) |
| `Tab` | Shared Tactical Map (`LMB` draw route, `RMB` ping, `Z` undo, `C` clear) |
| `H` | Toggle in-game controls card |
| `Esc` | Title & Co-op Lobby Menu |
| `F2` | Cycle weather & time of day (Wet Night / Dry Night / Rainy Day / Clear Day) |

## Release Security

See [SECURITY.md](SECURITY.md) for the release verification pipeline, SHA-256 manifest format, and auditable launcher source ([launcher/Program.cs](launcher/Program.cs)).

## Building From Source

- **Game:** Open `project.godot` in Godot 4.7.2 (standard editor for solo/LAN, or GodotSteam 4.7.2 export templates for Steam Spacewar builds). Regenerate baked 2.5D art layers via `python tools/bake_art.py` (requires Pillow).
- **Launcher:** Run `launcher\build_launcher.cmd` (uses built-in Windows .NET `csc.exe`, zero external dependencies).
