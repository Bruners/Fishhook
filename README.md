# Fishhook: Forever

Compact World of Warcraft Forever (`1.60.1`, Interface `16001`) fishing addon combining **Fishbringer**-style zone/skill tracking with **Forever Fishing**-style one-button casting, reeling, auto-lures, equipment swapping, and vendor/training waypoints.

## Features

- **HUD Styles & Compact Layout (`328px`):** Selectable **Transparent**, **Minimal** (default), or **Framed (Gold)** style via Settings or `/fh style`, with adjustable scale (`75%–150%`), lockable position (`Alt+Drag` always works), `### +## / ### (### effective)` skill readouts, and an optional persistent **Session Catch Log** in the hover tooltip.
- **Auto-Show on Pole Equip:** Appears automatically when a fishing pole is equipped (or toggle manually with `/fh show`).
- **Zone & Subzone Fishing Skill Database:** Built-in locale-safe `uiMapID` table with subzone overrides (e.g., *Bay of Storms*, *Jaguero Isle*, *Jademir Lake*), fishable instances, and passive fallback to `LibTouristClassic-1.0` / `LibTourist-3.0` if installed.
- **Fishbringer Progression & Training Alerts:** Live catch chance %, `%d%% chance to skill up (%d fish)` readout, session/level counters, and training cap alerts (`75` / `150` / `225`) with a clickable `Train next rank!` HUD trigger and `/fh train`.
- **One-Button Cast / Reel / Lure (`SPACE` by default):**
  - Applies a bag lure to your fishing pole when needed (`Smart`, `Always`, or `Off` modes; `Strongest Available` or `Lowest Sufficient` priority; configurable re-apply threshold; `Icon + Compact` or `Icon + Full Name` HUD format).
  - Casts Fishing when ready, with optional `Shift + Keybind` quick recast (`/stopcasting` + `/cast`) for pools.
  - Reels in via `INTERACTTARGET` while channeling Fishing, temporarily enabling `SoftTargetInteract` via `C_CVar.SetTempCVar` and restoring it immediately afterward.
  - Clears overrides automatically when moving, swimming, falling, flying, in combat, dead, typing in chat, or unequipping your pole so `Spacebar` acts normally as Jump.
- **Equipment Manager & In-Combat Weapon Swap:**
  - Automatically finds your best bag fishing pole and `+Fishing` gear (`ITEM_MOD_FISHING_SHORT`) while saving your combat main-hand, off-hand, and armor in `FishhookCharDB`.
  - Swap via the `50x50` Forever-styled **Minimap button**, **Addon Compartment**, **LibDataBroker-1.1** (e.g., Bazooka/Titan), `/fh gear`, or the `Toggle Fishing Gear` keybind (`Bindings.xml`).
  - If pulled into combat with a pole equipped, displays an `UIErrorsFrame` alert and turns the HUD action pill into a clickable red **`Equip Weapons`** secure macro button (`SecureActionButtonTemplate`) that immediately equips your saved combat weapons and restores fishing armor after combat ends.
- **Zone Lure Vendors & Star Targeting:**
  - When out of bag lures, displays `Buy lures: <Hub>` when far, switches to `Buy lures: <Vendor>` on approach, and sets both `/way` (TomTom) and a clickable Blizzard `[Map Pin]` (`C_Map.SetUserWaypoint`) on click or `/fh lure`.
  - Once a pin is active and you are near the vendor, switches to `Target: <Vendor>` so clicking targets the vendor and applies the Star raid marker (`/tm [exists] !1`).
- **3-Page Native Blizzard Settings & Controller Support:** Vertical-layout panels under `AddOns → Fishhook` (`Fishhook`, `Casting & Lures`, `Controller`) with dependent setting dimming, **Reset HUD Position**, **Right-Click Opens Options** toggle, and auto-detected Xbox / PlayStation / Switch button glyphs.

## Installation

1. Copy the `Fishhook` folder (`f:\Github\Fish\Fishhook`) into your WoW Forever client's `Interface\AddOns\` directory:
   `World of Warcraft\_forever_\Interface\AddOns\Fishhook`
2. Restart the client or type `/reload`.

## Slash Commands

- `/fh` or `/fishhook` — Open Blizzard Options → AddOns → Fishhook
- `/fh show` — Toggle manual HUD visibility
- `/fh gear` — Toggle between fishing gear and saved combat gear
- `/fh style` — Cycle between `Minimal`, `Framed (Gold)`, and `Transparent`
- `/fh lock` — Lock / unlock HUD dragging (`Alt+Drag` works even when locked)
- `/fh lure` — Set `/way` and Blizzard map pin to the nearest friendly lure vendor in this zone
- `/fh train` — Set waypoint to the next Fishing rank trainer, book vendor, or quest NPC
- `/fh status` — Print live skill, zone source, action state, and `SoftTargetInteract` TempCVar status
- `/fh clear` — Clear the session catch log and session counter
- `/fh reset` — Reset HUD position and session catch counter

## Localization

Fishhook ships an addon-local string catalog (`Locales/Base.lua`) covering all `202` keys, with automatic English fallback:

| Locale | Language | Status |
|---|---|---|
| `enUS` / `enGB` | English | Complete (base catalog) |
| `deDE` | German | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `frFR` | French | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `esES` | Spanish (Spain) | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `esMX` | Spanish (Latin America) | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `ptBR` | Portuguese (Brazil) | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `itIT` | Italian | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `ruRU` | Russian | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `koKR` | Korean | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `zhCN` | Simplified Chinese | Initial translation (unreviewed; automated key & placeholder parity verified) |
| `zhTW` | Traditional Chinese | Initial translation (unreviewed; automated key & placeholder parity verified) |

## Optional Libraries

Fishhook works out of the box with zero external dependencies. Optional integrations activate automatically if installed:
- **LibStub** + **LibTouristClassic-1.0** or **LibTourist-3.0** — Zone fishing level fallback for unlisted areas.
- **LibStub** + **LibDataBroker-1.1** — Data broker feed and click/tooltip integration for display addons (e.g., Bazooka).
