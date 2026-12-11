# Fishhook: Forever — Next Session Plan

## 1. Current State Snapshot
- **Target Client:** WoW Forever (`forever`, pinned `1.60.1.71037`, `## Interface: 16001`, commit `734f065329cff4992835b01a84f210a297db91b6`).
- **Addon Root:** `f:\Github\Fish\Fishhook\` (`1` TOC with `## Title: Fishhook: Forever` and `## X-Curse-Project-ID: 1866113`, `22` TOC references, `1` `128x128` 32-bit RGBA TGA icon, `Bindings.xml`).
- **SavedVariables:** `FishhookDB` (account-wide), `FishhookCharDB` (per-character, including `sessionLog`).
- **Locales Shipped:** `Locales/Base.lua` (`enUS`/`enGB`) plus all `10` official client locales (`deDE`, `frFR`, `esES`, `esMX`, `ptBR`, `itIT`, `ruRU`, `koKR`, `zhCN`, `zhTW` — `206` keys each, `0` parity errors, `0` unused/missing keys; all 10 non-English locales are initial unreviewed translations).
- **Latest Static Validation:** `validate-addon.mjs "f:\Github\Fish\Fishhook" --target forever` passed (`Checked 1 TOC(s), 22 reference(s), 1 TGA texture(s)`, `0` errors, `0` warnings).
- **Hard Constraints:**
  - Never write or modify files outside `f:\Github\Fish` (user copies `f:\Github\Fish\Fishhook` → `_forever_\Interface\AddOns\Fishhook` and runs `/reload`).
  - Keep all Lua strictly WoW Lua 5.1 compatible (no `//`, no `goto`, no `table.unpack`).
  - Never call protected/restricted APIs (`EquipCursorItem`, `TargetUnit`, `SetRaidTarget`) directly from tainted addon Lua; keep them inside `SecureActionButtonTemplate` macros (`/equipslot`, `/targetexact`, `/tm [exists] !1`) with `InCombatLockdown()` guards around all protected frame geometry, visibility, and `SetAttribute` updates.
  - Keep `FISHHOOK_*` setting IDs and `FishhookDB`/`FishhookCharDB` keys stable across refactors so user settings and saved combat gear never reset.
  - Distinguish offline static validation from live in-game WoW Forever client acceptance.

---

## 2. Workstream 1 — Performance & GC Optimizations (Completed)

### 2.1 Cache Bag Lure Scans ([State.lua](file:///f:/Github/Fish/Fishhook/Core/State.lua))
- Pre-build `LURE_BY_ITEM_ID` once from `ns.LureData.LURES` at load time instead of allocating a temporary `lureLookup` table inside `FindBagLures()`.
- Add `bagLuresDirty = true`, `cachedBagLures = {}`, and `nextLureCooldownExpiry = 0` (if any bag lure was skipped due to `dur > 1.5s`).
- Only scan bags `0..NUM_BAG_SLOTS` when `bagLuresDirty` is true (marked dirty on `BAG_UPDATE_DELAYED`, `SKILL_LINES_CHANGED`, `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD`, or when `GetTime() >= nextLureCooldownExpiry`).
- **Benefit:** Eliminates per-second bag container scans and table allocations during the `1.0s` active-lure ticker.

### 2.2 Lightweight `BAG_UPDATE_DELAYED` Refresh ([Init.lua](file:///f:/Github/Fish/Fishhook/Init.lua))
- Split `BAG_UPDATE_DELAYED` out of `FullRefresh()`.
- On looted fish/bag changes, mark `State:MarkBagLuresDirty()`, call `State:SelectPendingLure()`, update bindings (`if not InCombatLockdown()`), and call `HUD:Update()` instead of re-scanning all 18 equipment slots with `C_Item.GetItemStats()` and re-querying zone/vendor tables on every catch.
- Refresh `Equipment:SyncSecureButtons()` on `BAG_UPDATE_DELAYED` only when needed (e.g., if `pendingSecureSync` is set and out of combat).

### 2.3 Dirty-Check `HUD:ApplyStyle()` ([HUD.lua](file:///f:/Github/Fish/Fishhook/UI/HUD.lua))
- Cache `(lastStyle, lastScale, lastShowProgress, lastDragging)` in `HUD:ApplyStyle()`.
- Skip redundant `SetScale`, `SetColorTexture`, `SetShownState`, `SetHeight`, and corner-diamond show/hide loops when style inputs have not changed during the `1.0s` ticker or movement events.

### 2.4 Minor Dead-Code Cleanup
- Remove unused `State:CalculateCatchesToNext()` wrapper in [State.lua](file:///f:/Github/Fish/Fishhook/Core/State.lua) (if no callers exist).
- Remove unused `VendorData:FormatWayCommand()` in [Vendors.lua](file:///f:/Github/Fish/Fishhook/Data/Vendors.lua) (check callers across `Fishhook/` first).

---

## 3. Workstream 2 — Add All Remaining Official WoW Client Locales (Completed)

- **Current:** `Base.lua` (`enUS`/`enGB`) + 10 client locales (`206` keys each).
- **Remaining 9 `GetLocale()` client locales (added):** `frFR`, `esES`, `esMX`, `ptBR`, `itIT`, `ruRU`, `koKR`, `zhCN`, `zhTW`.
- **Implementation Rules (per `wow-addon-development/references/LOCALIZATION.md`):**
  1. Create `Fishhook/Locales/<locale>.lua` for all 9 locales, loaded in [Fishhook.toc](file:///f:/Github/Fish/Fishhook/Fishhook.toc) right after `Locales\deDE.lua` and before `Data\Zones.lua`.
  2. Guard each file with `if GetLocale() ~= "<locale>" then return end` and encode in UTF-8 without BOM.
  3. Include an honest top comment on each new/unreviewed file:
     `-- Note: Initial <Language> translation (unreviewed; placeholder parity verified against Base.lua).`
  4. Translate all `206` live keys naturally into established WoW terminology (e.g., Fishing skill, lure, bait, trainer, gamepad glyphs), keeping exact `%d`, `%s`, `%.1f`, and `%%` specifier counts/types.
  5. Keep Blizzard Settings labels concise (~26–28 chars left column, ~22–24 chars dropdown items) and HUD Row 1–4 strings compact so nothing truncates or wraps awkwardly at `328px` HUD width.
  6. Note: Zone names, subzone names, spells, poles, and lures already localize natively via Blizzard APIs (`C_Map`, `C_Spell`, `C_Item`, `GetSubZoneText`). `Zones.lua` `fish` tooltip notes remain English unless localized later.

---

## 4. Workstream 3 — Docs, Matrix & Packaging Sync (Completed)

1. Update [README.md](file:///f:/Github/Fish/README.md) to reflect all shipped features:
   - HUD styles (`Transparent`, `Minimal`, `Framed (Gold)`), `(### effective)`, `%d%% chance to skill up (%d fish)`, training rank alerts + `/fh train` waypoints.
   - Equipment Manager (best pole + `+Fishing` gear auto-detection, Minimap button with `50x50` Forever ring alignment, LibDataBroker / Bazooka integration, `Toggle Fishing Gear` keybind, and clickable in-combat `Equip Weapons` HUD button + post-combat armor restore).
   - Zone Lure Vendor hints with `/way` + clickable Blizzard `[Map Pin]`, proximity hub → NPC switch, and `/tm [exists] !1` Star targeting via `Target: <Vendor>`.
   - 3-page native Blizzard Settings panel (`Fishhook`, `Casting & Lures`, `Controller`) and all slash commands (`/fh`, `show`, `gear`, `style`, `lock`, `lure`, `train`, `status`, `reset`).
   - Shipped locales list & review status (`enUS` complete; `deDE` + added locales marked initial/unreviewed until native review).
2. Update [REQUIREMENTS.md](file:///f:/Github/Fish/docs/plans/fishhook-v1/REQUIREMENTS.md) and [IMPLEMENTATION-MATRIX.md](file:///f:/Github/Fish/docs/plans/fishhook-v1/IMPLEMENTATION-MATRIX.md) with new slices (`REQ-13+` for Equipment Manager, Combat HUD Weapon Swap, Lure & Training Waypoints, Vendor Targeting, 3-Page Settings, Performance Caching, Multi-Locale) and current verification state.
3. Review [`.pkgmeta`](file:///f:/Github/Fish/.pkgmeta) against `wow-curseforge-packaging` if preparing a CurseForge release ZIP.

---

## 5. Pending In-Game Verification Checklist (WoW Forever `1.60.1`)

After copying `f:\Github\Fish\Fishhook` → `_forever_\Interface\AddOns\Fishhook` and running `/reload`, test:
1. **HUD & Text Layout:** Verify `328px` HUD width cleanly renders `156 +75 / 225 (231 effective)` and `25% chance to skill up (4 fish)` alongside `X this lvl · Y session` without overlap.
2. **Options Panel (`/fh`):** Verify all 3 pages (`Fishhook`, `Casting & Lures`, `Controller`), section headers, **Reset HUD Position** button, dependent indentation (`Auto-Lure Mode = Off` grays out priority/threshold; `Enable Gamepad Casting = Off` grays out gamepad hints/glyphs/bind), no `...` label truncation, and gamepad navigation.
3. **Minimap Button:** Verify `50x50` border + `22x22` circular-masked blue hook is dead-center with no duplicate inner gold rim.
4. **Right-Click HUD Guard:** Uncheck **Right-Click Opens Options** and verify HUD right-click stops opening Settings while hover tooltips and Alt+Drag still work.
5. **In-Combat Weapon Swap:** Equip fishing gear via Fishhook, enter combat, confirm `UIErrorsFrame` warning + red `Equip Weapons` HUD pill, click HUD pill to swap back to saved combat weapons immediately, and confirm fishing armor restores on combat end.
6. **Lure Vendor `/way` & Star Mark:** With 0 lures in bags, confirm `Buy lures: <Hub>` when far → click to verify `[Map Pin]` in chat → approach town to verify switch to `Buy lures: <Vendor>` → verify `Target: <Vendor>` when pin is active & near → click to target vendor and apply Star marker with zero Swatter errors.
7. **Training Waypoints:** Click `Train next rank!` (when capped at `75`/`150`/`225`) and run `/fh train` across tiers (`75`, `150`, `225`, `300`).
8. **Trimmed Tooltip, Session Catch Log & Reset Modes:** Catch a few fish/items, hover the HUD to verify HUD-duplicated stats are omitted and caught items appear with quality colors, icons, and counts under `Session Catch Log`; run `/reload` to verify mid-session persistence; test **Reset Session** modes (`On Login`, `On Zone Change`, `On Pole Equip` including combat weapon swap continuity, and `Manual Only`); verify `FishhookCharDB.catchHistory` retains compact numeric `itemID`/zone counts; and test both **Clear Session Catch Log** and `/fh clear`.

---

## 6. Quick Validation Commands for Next Session

Run Forever static validator:
```powershell
node "F:\Github\WoWAddonAPIAgents\plugins\wow-addon-dev\skills\wow-addon-development\scripts\validate-addon.mjs" "f:\Github\Fish\Fishhook" --target forever
```

Run multi-locale key & format-specifier parity check across all `Fishhook/Locales/*.lua`:
```powershell
node -e '
const fs = require("fs"), path = require("path");
const dir = "f:/Github/Fish/Fishhook/Locales";
const extract = (src, re) => {
  const m = new Map();
  for (const line of src.split(/\r?\n/)) {
    const res = re.exec(line);
    if (res) m.set(res[1], res[2]);
  }
  return m;
};
const specs = s => (s.match(/%(?:%|[0-9$.]*[sdfiuoxXeEgGc])/g) || []).join(",");
const base = extract(fs.readFileSync(path.join(dir, "Base.lua"), "utf8"), /^\s*([A-Z0-9_]+)\s*=\s*"((?:\\.|[^"])*)"/);
let totalErrs = 0;
for (const file of fs.readdirSync(dir).filter(f => f !== "Base.lua" && f.endsWith(".lua"))) {
  const loc = extract(fs.readFileSync(path.join(dir, file), "utf8"), /^\s*L\.([A-Z0-9_]+)\s*=\s*"((?:\\.|[^"])*)"/);
  let errs = 0;
  for (const [k, v] of base) {
    if (!loc.has(k)) { console.error(file, "missing:", k); errs++; }
    else if (specs(v) !== specs(loc.get(k))) { console.error(file, "spec mismatch:", k); errs++; }
  }
  for (const k of loc.keys()) {
    if (!base.has(k)) { console.error(file, "extra:", k); errs++; }
  }
  console.log(`${file}: ${loc.size}/${base.size} keys, errors=${errs}`);
  totalErrs += errs;
}
if (totalErrs > 0) process.exit(1);
'
```
