# ⚔️ Blade Arena
![Blade Arena](Blade%20Arena_Neon%20Combat%20Showcase.png)

A fast-paced sword-fighting arena built in **two ready-to-play versions**:
1. **Instant Offline HTML5 (`index.html` / `BladeArena.html`)** — Play right in any browser (or live via **GitHub Pages**) with **Sparring Bots**, **1v1 Duel**, and **2-Player Local PvP**.
2. **Roblox Studio Multiplayer (`BladeArena.rbxlx`)** — Full server-authoritative Roblox PvP arena with glowing energy blades, 3-hit combos, guard-breaking heavy strikes, i-frame dashes, energy shields, jump pads, health orbs, kill streaks, and 3 selectable fighter classes.

> **Instant Solo Testing:** Both versions automatically include **AI Sparring Bots** so you can fight right away!

---

## 🌐 Play in Browser (HTML5 / GitHub Pages)

- **Locally:** Double-click `BladeArena.html` (or `index.html`). Zero downloads or internet required!
- **On GitHub Pages:** In your GitHub repo, go to **Settings → Pages → Build and deployment → Source: Deploy from a branch (`main` / `/ (root)`)** → **Save**. Your live game URL will be:
  `https://<your-username>.github.io/<repo-name>/`

---

## 🚀 How to Play / Open in Roblox Studio

### Option 1 — Double-Click Place File (Easiest)
1. Install / open **Roblox Studio**.
2. Open **`BladeArena.rbxlx`** directly (`File → Open from File...`).
3. Click **Play** (or **Test → Start Server → 2+ Players** to fight yourself in multiplayer!).

### Option 2 — One-Paste Installer (Any Blank Place)
1. Create a new **Baseplate** game in Roblox Studio.
2. Open **View → Command Bar**.
3. Copy the entire contents of **`STUDIO_INSTALLER.luau`**, paste it into the Command Bar, and press **Enter**.
4. Click **Play**!

### Option 3 — Rojo Workflow
This repo also includes `default.project.json` and clean Luau sources under `src/`:
```bash
rojo serve
```
Then connect using the Rojo plugin inside Roblox Studio.

---

## 🎮 Controls

| Action | PC | Mobile / Touch |
|---|---|---|
| **Move** | `WASD` | Virtual thumbstick |
| **3-Hit Light Combo** | `Left Click` or `E` | Tap **SLASH** |
| **Heavy Attack (Guard Break)** | `Right Click` or `R` | Tap **HEAVY** |
| **Dash (Invulnerability Frames)** | `Q` | Tap **DASH** |
| **Block / Energy Shield** | Hold `F` | Hold **BLOCK** |
| **Switch Fighter Class** | Click **CLASS** (top-left) | Tap **CLASS** (top-left) |

> **Tip:** Press `Shift` to enable ShiftLock if you want camera-locked dueling!

---

## 🛡️ Fighter Classes

| Class | Blade | HP | Speed | Specialty |
|---|---|---|---|---|
| **STRIKER** | Cyan | 100 | 19 | Balanced fighter with reliable combos |
| **ASSASSIN** | Violet | 82 | 23 | Fastest dash & higher damage multiplier |
| **TITAN** | Amber | 140 | 16.5 | Huge HP pool, longest blade, strongest shield |

---

## 🏆 Features Included
- **Procedural Floating Sky Arena** (`ArenaBuilder.luau`): Raised center duel dais with ramps, 4 cover pillars, glowing jump pads, containment barrier, twilight skyline, and bloom lighting.
- **Server-Authoritative Combat** (`CombatServer.luau`): All hitboxes, damage, stamina, cooldowns, i-frames, knockback, and guard-break stuns run strictly on the server (anti-exploit).
- **Kill Streaks & Leaderboard**: Classic Roblox `leaderstats` (`Kills`, `Deaths`, `Streak`, `Best`), glowing **streak crown** at 3+ KOs, sliding kill feed, and announcer banners (`DOUBLE KO`, `KILLING SPREE`, `RAMPAGE`, `UNSTOPPABLE`, `GODLIKE`).
- **Health Orbs**: Glowing emerald orbs spawn around the arena and restore `+32 HP` + stamina.
- **Zero Broken Assets**: Energy blades, slash arcs, hit sparks, floating damage numbers, shields, and HUD are all built procedurally in Luau with no external asset IDs required!

---

## ⚙️ Easy Customization

Open `src/ReplicatedStorage/Shared/GameConfig.luau` (or `ReplicatedStorage → Shared → GameConfig` inside Studio) to tweak:
- Damage, knockback, range, and cooldowns for Light/Heavy/Dash/Block
- Class HP, speed, blade colors, and blade length
- Arena radius, jump pad boost, and health orb respawn timer
- `GameConfig.Bots.Enabled = false` if you want real players only (no bots)
- `GameConfig.Bots.MinTotalFighters` to change how many bots fill empty slots

After editing any file in `src/`, run:
```bash
python build_rbxlx.py
```
to rebuild `BladeArena.rbxlx` and `STUDIO_INSTALLER.luau`.

---

## 📁 Project Structure
```text
roblox-blade-arena/
├── BladeArena.rbxlx
├── STUDIO_INSTALLER.luau
├── default.project.json
├── build_rbxlx.py
├── README.md
└── src/
    ├── ReplicatedStorage/Shared/
    │   ├── GameConfig.luau
    │   └── WeaponBuilder.luau
    ├── ServerScriptService/
    │   ├── ArenaBuilder.luau
    │   └── CombatServer.luau
    └── StarterPlayer/StarterPlayerScripts/
        ├── HudController.luau
        └── CombatClient.luau
```
