# Fishhook: Forever — Implementation Matrix (v0.1.0)

## Checkpoint
- **Last Action:** Applied High + Medium hot-path optimizations, trimmed HUD tooltip + added persistent Session Catch Log (`showSessionLog`, `/fh clear`), rebranded to **Fishhook: Forever** with `1024x1024` logo + CurseForge Project ID `1866113`, wired `CF_API_KEY` upload in `.github/workflows/release.yml`, and removed unused `LibTourist` fallback (`200/200` keys across all 11 locales).
- **Pending User Action:** Review/push local commits (or tag next beta when ready), copy `f:\Github\Fish\Fishhook` → `_forever_\Interface\AddOns\Fishhook`, run `/reload`, and execute the Section 5 in-game verification checklist in [NEXT-SESSION-PLAN.md](NEXT-SESSION-PLAN.md).

## Requirement Matrix

| REQ ID | Slice | Owner | Files | Implementation Status | Static Checks | Simulator (UIForever) | In-Game (Forever) |
|---|---|---|---|---|---|---|---|
| `REQ-01` | Packaging, TOC, CI & Bindings | Core | `Fishhook/Fishhook.toc`, `Fishhook/Bindings.xml`, `Fishhook/Media/FishhookIcon.tga`, `.pkgmeta`, `.github/workflows/release.yml` | Implemented | Passed (`validate-addon.mjs`) | Not run | Not run |
| `REQ-02` | Zone & Subzone DB | Data | `Fishhook/Data/Zones.lua` | Implemented | Passed | Not run | Not run |
| `REQ-03` | Skill, Pole & Lure State | Core | `Fishhook/Data/Lures.lua`, `Fishhook/Core/State.lua` | Implemented | Passed | Not run | Not run |
| `REQ-04` | Fishbringer Math & Training Alerts | Core | `Fishhook/Core/State.lua`, `Fishhook/Init.lua` | Implemented | Passed | Not run | Not run |
| `REQ-05` | Compact HUD, Trimmed Tooltip & Catch Log | UI/Core | `Fishhook/UI/HUD.lua`, `Fishhook/Core/State.lua` | Implemented | Passed | Not run | Not run |
| `REQ-06` | One-Button Cast, Reel & Recast | Core | `Fishhook/Core/ActionController.lua` | Implemented | Passed | Not run | Not run |
| `REQ-07` | Auto-Lure Sequencing & Format | Core | `Fishhook/Data/Lures.lua`, `Fishhook/Core/State.lua`, `Fishhook/Core/ActionController.lua` | Implemented | Passed | Not run | Not run |
| `REQ-08` | SoftTarget TempCVar | Core | `Fishhook/Core/ActionController.lua`, `Fishhook/Init.lua` | Implemented | Passed | Not run | Not run |
| `REQ-09` | 3-Page Settings & Slash Commands | UI | `Fishhook/UI/Options.lua` | Implemented | Passed | Not run | Not run |
| `REQ-10` | Multi-Locale Catalog (11 Locales) | Locales | `Fishhook/Locales/Base.lua` + `deDE`, `frFR`, `esES`, `esMX`, `ptBR`, `itIT`, `ruRU`, `koKR`, `zhCN`, `zhTW` | Implemented (`enUS` complete; 10 locales initial unreviewed) | Passed (`206/206` key & placeholder parity, UTF-8 no-BOM) | Not run | Not run |
| `REQ-11` | Gamepad Hints & Focus Map | UI/Core | `Fishhook/UI/HUD.lua`, `Fishhook/UI/Options.lua`, `Fishhook/Core/ActionController.lua` | Implemented | Passed | Not run | Not run |
| `REQ-12` | Secret Value & Lockdown | Core | `Fishhook/Core/ActionController.lua`, `Fishhook/Core/Equipment.lua`, `Fishhook/Data/Vendors.lua`, `Fishhook/Init.lua` | Implemented | Passed | Not run | Not run |
| `REQ-13` | Equipment Manager, Minimap & LDB | Core/UI | `Fishhook/Core/Equipment.lua`, `Fishhook/UI/Minimap.lua`, `Fishhook/Bindings.xml` | Implemented | Passed | Not run | Not run |
| `REQ-14` | In-Combat Secure Weapon Swap | Core/UI | `Fishhook/Core/Equipment.lua`, `Fishhook/UI/HUD.lua`, `Fishhook/UI/Minimap.lua` | Implemented | Passed | Not run | Not run |
| `REQ-15` | Vendors, Trainers & Star Mark | Data/UI | `Fishhook/Data/Vendors.lua`, `Fishhook/UI/HUD.lua`, `Fishhook/UI/Options.lua` | Implemented | Passed | Not run | Not run |
| `REQ-16` | Hot-Path Caching & Light Refresh | Core/UI | `Fishhook/Core/State.lua`, `Fishhook/Core/ActionController.lua`, `Fishhook/Core/Equipment.lua`, `Fishhook/Init.lua`, `Fishhook/UI/HUD.lua`, `Fishhook/UI/Options.lua`, `Fishhook/Data/Vendors.lua` | Implemented | Passed | Not run | Not run |

## Static Validation Log
- `validate-addon.mjs "f:\Github\Fish\Fishhook" --target forever`: **Passed** (`Checked 1 TOC(s), 22 reference(s), 1 TGA texture(s).`, exit code `0`, `0` errors, `0` warnings).
- Multi-locale key, format-specifier, unused/missing symbol & Lua 5.1 parity check: **Passed** across all 21 Lua files and all 10 non-Base locale files (`deDE`, `frFR`, `esES`, `esMX`, `ptBR`, `itIT`, `ruRU`, `koKR`, `zhCN`, `zhTW`), `206/206` keys each, `0` unused keys, `0` missing keys, `0` unused methods, `0` BOMs.
- Simulator (`UIForever`) / Witchcraft MCP / In-game WoW Forever client checks: **Not run** (pending live client verification in `_forever_`).
