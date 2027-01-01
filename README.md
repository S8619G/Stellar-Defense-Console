# Stellar Defense Console

A tactical space defense game for Windows (x64 and arm64), Mac (Apple M-series and Intel) and Linux. Enemy fighters, Breachers, Attack Drones, nuclear missiles, Enemy Carriers and Siege Ships close in on the radar scope in rising waves. Defend the SDF Aegis with Interceptors, Gunships, the Defense Shield, the Firewall and the EMP, using a mouse, a touch screen or a game controller.

![Stellar Defense Console in battle](docs/screenshots/battle.png)

## Features

- An animated 3D radar dome with a sweep pulse and original synthesized audio.
- Defined waves in sets, with rising threats, a score multiplier and bonuses.
- Protect the convoy rounds between sets, where Interceptors defend a support fleet from Attack Drones and a hull-draining Breacher, helped by a Repair Tender.
- Damage effects: a nuke hit scrambles the console screen, and losing the ship brings up a red SYSTEMS OFFLINE screen before the score screen. The scramble and the low hull flicker can be switched off in Settings > SYSTEM (SCREEN EFFECTS).
- A console frame with an alert box, NAV DATA and a hull gauge with percentage. Below 6% hull, the HULL bar flashes red and the screen flickers lightly.
- Interceptor squadrons, Gunships, a Stealth Interceptor special weapon with nukes or a PULSE BOMB that freezes enemies, Rapid Repair and Jump.
- Gunships sent to the same target fly side by side, two or three together under one GUNSHIPS x2 or x3 icon.
- A breach alert: while a Breacher is hacking the ship, the ship fill flashes red and black stripes and NAV DATA shows INTRUSION DETECTION.
- A FRAME RATE setting (STANDARD at 60 frames a second, or SMOOTH to match the screen).
- Easy, Normal and Hard difficulty, and optional automatic modes.
- English and Spanish (Latin American). The game follows the computer's language, and LANGUAGE in Settings > SYSTEM changes it. The Spanish text has not been checked by a native speaker yet.
- High scores with per-battle stats; settings saved on the computer.
- Game controller support with remappable buttons.
- Settings in three tabs: GAME (difficulty and automatic modes), SYSTEM (sound, screen, controller, language) and ABOUT (version, updates and what is new).
- In-game updates from this page: the game checks for a newer version at startup and can download, check and swap it in place, keeping the previous version for GO BACK.

![SYSTEMS OFFLINE screen with the score screen in front](docs/screenshots/systems_offline.png)

## Supported computers

| Computer | Download |
|---|---|
| Windows PC with an Intel or AMD processor (x64) | `Stellar_Defense_Console_<version>_Windows_x64.exe.zip` |
| Windows PC with an ARM processor (arm64), such as a Surface Pro or Snapdragon laptop | `Stellar_Defense_Console_<version>_Windows_arm64.exe.zip` |
| Mac with an Apple M-series chip (M1 or later) or an Intel processor | `Stellar_Defense_Console_<version>_Mac.zip` (one Universal app for both) |
| Linux PC with an Intel or AMD processor (x86_64) | `Stellar_Defense_Console_<version>_Linux.tar.gz` |

## Download and play

Ready-to-play copies are on the [Releases](https://github.com/S8619G/Stellar-Defense-Console/releases) page.

- **Windows:** download the `.exe.zip` for your PC, extract the `.exe` from it and double-click it. The game is not code-signed, so Windows may show "Windows protected your PC". Click **More info**, then **Run anyway**.
- **Mac:** open the `.zip` and drag **Stellar Defense Console** to Applications. The app is not notarized. The first time, macOS may say it cannot check the app. Close that message, open **System Settings > Privacy & Security**, scroll down and click **Open Anyway** next to Stellar Defense Console.
- **Linux:** extract the `.tar.gz` and run `Stellar_Defense_Console_Linux.x86_64`.

No installation or extra software is needed.

## Updates

At startup, the game checks this page for a newer version. If one is available, a message offers LATER, SKIP THIS VERSION and UPDATE NOW. UPDATE NOW downloads the new version, checks it against `SHA256SUMS.txt`, swaps it in place under the same file name and reopens the game; settings and high scores are kept. If anything goes wrong, the current version stays. The previous version is kept, and **Settings > ABOUT > GO BACK** returns to it. The startup check can be switched off with **CHECK AT STARTUP** on the ABOUT tab, and **CHECK NOW** checks at any time. If the game sits in a protected folder, the computer asks for permission first. On a Mac, if the app is still in the Downloads folder or another temporary place, the game asks to move it to Applications first.

The in-game updater looks for the exact file names listed above, so release files keep these names. The game file inside each download has no version in its name (for example `Stellar_Defense_Console_Windows_x64.exe`), so the name stays correct after an update; the version shows on the ABOUT tab.

On Windows laptops with two graphics chips, Windows chooses which one the game uses, usually the low-power one. To use the powerful card, open **Windows Settings > System > Display > Graphics**, or the Nvidia or AMD control panel, and choose it for the game.

**Photosensitivity warning:** the game contains flashing lights, full-screen flashes, screen scramble and flicker effects, and pulsing images. The screen scramble and the low hull flicker can be switched off in **Settings > SYSTEM > SCREEN EFFECTS**. See [NOTICE.md](NOTICE.md) before playing.

## Controls

Click or tap the console buttons along the bottom of the screen: RAPID REPAIR, JUMP, DEFENSE SHIELD, FIREWALL, LAUNCH INTERCEPTORS and LAUNCH GUNSHIP. The gear button opens Settings. Esc closes menus.

### Game controller

Xbox-style and PlayStation-style controllers are supported. Buttons can be changed in **Settings > SYSTEM > CONTROLLER**.

![Controller settings](docs/screenshots/controller.png)

| Button | In battle |
|---|---|
| A (Cross) | Launch Interceptors |
| B (Circle) | Defense Shield on/off |
| X (Square) | Launch Gunship |
| Y (Triangle) | Firewall on/off |
| RB (R1) | Rapid Repair |
| LB (L1) | Jump, held for one second |
| LT (L2) | Launch Stealth Interceptor (with a PULSE BOMB charge: short press for nukes, hold 1 second for the PULSE BOMB) |
| RT (R2) | Use EMP |
| MENU (Options) | Opens or closes Settings (pauses the battle) |
| D-pad or left stick | Highlights the console buttons, the special weapon and the EMP; A presses the highlighted button |

In menus, the D-pad or left stick moves the highlight, A selects and B goes back. In Settings, LB and RB switch tabs.

## Running from source

1. Install [Godot 4.7](https://godotengine.org/download).
2. Download this repository (green **Code** button > **Download ZIP**) and extract it.
3. In Godot's Project Manager, click **Import**, choose the `project.godot` file and open it.
4. Press F5 to play.

Many balance values can be changed in the Godot Inspector on the **Contacts** node.

## License

Copyright (c) 2026 S8619G. All rights reserved. The source is published for viewing only; see [LICENSE](LICENSE). Built with the Godot Engine, which is licensed separately under the MIT License; see [NOTICE.md](NOTICE.md).
