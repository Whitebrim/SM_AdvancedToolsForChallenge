# Advanced Tools for Scrap Mechanic Challenge Builder

Makes the tools from the **Advanced Tools** mod ([Workshop 2851449097](https://steamcommunity.com/sharedfiles/filedetails/?id=2851449097)) — most importantly the **Block Editor** — available inside **Challenge Builder** mode (creating / editing challenges).

> **No mod content is copied.** The Workshop mod stays untouched in its workshop folder; this package only references it through filesystem junctions and adds bridge files into the game install.

## TL;DR — install

1. Subscribe to [Advanced Tools](https://steamcommunity.com/sharedfiles/filedetails/?id=2851449097) on the Workshop
2. Close Scrap Mechanic
3. Open PowerShell in this folder (`Shift+Right Click` → "Open PowerShell window here")
4. Run:
   ```powershell
   powershell -ExecutionPolicy Bypass -File install.ps1
   ```
   If the game isn't at `E:\SteamLibrary\...`:
   ```powershell
   powershell -ExecutionPolicy Bypass -File install.ps1 -GamePath "C:\Path\To\Scrap Mechanic"
   ```
5. Launch the game → Challenge → *Build a New Level* (or open an existing one).
   Open your inventory (`Tab`), search for "Fant" or the tool name, drag the tool onto a hotbar slot. The vanilla starting hotbar is untouched.

To remove:
```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

## What works / what doesn't

| Feature              | Status                                                                       |
|----------------------|------------------------------------------------------------------------------|
| Block Editor         | ✅ fully functional (GUI, LMB / RMB, copy UUID, copy I/O, paste, rotate…)   |
| Multi-Connect Tool   | ✅ works                                                                      |
| Paint Bucket         | ✅ works                                                                      |
| Measurement Tool     | ✅ works                                                                      |
| Gravity Gun          | ✅ works                                                                      |
| Fly Mode (Q)         | ⚠ disabled — its autoTool conflicted with Challenge mode's `/test` chat cmd |
| Inventory names      | ✅ shown                                                                      |
| Inventory tooltips   | ✅ shown                                                                      |
| Inventory icons      | ✅ shown (composited into the vanilla challenge icon atlas)                  |
| 3D model in hand     | ✅ shown (uses patched `.rend` files with rewritten `$CONTENT_DATA` paths)   |

## Why all this gymnastics

In Scrap Mechanic, **Workshop mods of type "Blocks and Parts" do not load in Challenge mode** — neither when creating a new challenge nor when editing an existing one. This is engine (C++) behaviour and we can't fix it directly. Confirmed via the game logs:

- In `Survival` / `FlatTerrain` / `Custom Game`, mods load via the `dependencies` field stored in the world's `.world` save file.
- In `ChallengeBuilder` mode, `Active UGC Content` contains **only** the challenge level itself (`Local: true`); Workshop mods are ignored.
- Adding a `dependencies` field to the challenge's `description.json` is silently ignored (tested).
- Local mods in `User_xxx/Mods/` are not scanned for Challenge mode either.

So the trick is **not "load the mod"** but **register the mod's tools directly** in the game's `ChallengeData/Tools/toolsets.json`, bypassing the UGC system entirely.

## Architecture

```
ChallengeData/
├── Tools/
│   ├── toolsets.json                       (MODIFIED) adds advanced_tools_bridge
│   ├── ToolSets/
│   │   └── advanced_tools_bridge.json      (NEW)      registers tool UUIDs;
│   │                                                  previewRenderable points
│   │                                                  at the patched .rend files
│   └── AdvancedTools_Patched/              (NEW)      generated .rend wrappers
│       └── Fant_*/Fant_*.rend                with $CONTENT_DATA rewritten so
│                                             meshes resolve correctly
├── Scripts/
│   ├── AdvancedTools/                      (JUNCTION) → workshop/2851449097/
│   │                                       so $CHALLENGE_DATA/Scripts/AdvancedTools/*
│   │                                       passes Lua VM's path whitelist
│   └── AdvancedToolsShim/                  (NEW)      thin shim scripts
│       ├── path_translate.lua                hooks dofile / preloadRenderables /
│       │                                     createGuiFromLayout / createEffect.
│       │                                     For .rend paths it redirects to
│       │                                     AdvancedTools_Patched; for everything
│       │                                     else it routes through the junction.
│       └── Fant_*_shim.lua                   loads path_translate, then dofiles
│                                             the real mod script
├── Gui/
│   ├── IconMapChallenge.xml                (MODIFIED) extra <Index> entries for
│   │                                                  Fant tool UUIDs
│   ├── IconMapChallenge.png                (MODIFIED) Fant icons composited into
│   │                                                  the empty area at y=576
│   └── Language/English/
│       └── inventoryDescriptions.json      (MODIFIED) adds tool names + tooltips
└── ...
```

### The key trick: shim for `$CONTENT_DATA`

The mod's scripts use `$CONTENT_DATA/...` paths — these only resolve when the engine knows the mod as active UGC. In Challenge mode the mod is not active, so `$CONTENT_DATA` doesn't resolve.

`path_translate.lua` hooks the Lua functions that take paths:

```lua
local oldDofile = dofile
dofile = function( path )
    return oldDofile( path:gsub( "%$CONTENT_DATA",
                                 "$CHALLENGE_DATA/Scripts/AdvancedTools" ) )
end
-- same for sm.tool.preloadRenderables, sm.gui.createGuiFromLayout, sm.effect.createEffect
```

`$CHALLENGE_DATA/Scripts/AdvancedTools` is a **directory junction** to the mod's root inside the Workshop folder. No mod content is copied — the engine just sees the mod through a filesystem symlink.

### Safety guards

- **No autoTools.** `Fant_Fly` and `Tools_Overwrite` were autoTools that broke Challenge mode (they hooked `sm.game.bindChatCommand` and clashed with the `/test` command from `ChallengeGame.lua`, which then crashed `saveReminderTick` every tick → infinite hang).
- **Player's hotbar is not modified** — the bridge only registers the tools with the engine. You drag them onto the hotbar yourself from the inventory. This means: no "Block Not Found" entries if the Workshop mod is missing, and the install is non-invasive for the player-facing UX.

## Will this affect people who download my challenge?

**No.** A published challenge contains only `description.json`, `challengeLevel.json`, and the blueprints — that's the level data. Tools, your hotbar, the shim scripts, the junctions — all that is local to your machine. When someone else downloads the challenge:

- Their game runs with **their** files (unmodified)
- The level loads as a plain challenge
- Every block in it is vanilla

⚠ **What to avoid**:

- Don't put Fant tools into the `Challenge Chest` inside the level — they'd then be referenced by the published challenge.
- Don't use blocks from other mods in the level itself.

The Block Editor itself **only moves existing blocks around**; it doesn't add any mod-specific block types — so it's safe by construction.

## When to re-run install

Run `install.ps1` again after:

- Steam validates / updates the game
- A full game reinstall
- Removing or moving this package folder

The script is idempotent — safe to re-run any number of times. `.bak` files are created on the first run only and survive subsequent installs.

## What's in here

- `payload/` — files added to the game install (new files)
- `patches/` — files that **replace** game files (originals are backed up by `install.ps1` as `*.bak`)
- `install.ps1` — installer
- `uninstall.ps1` — restores originals from `.bak` and removes everything `install.ps1` added

## `install.ps1` parameters

```powershell
install.ps1 -GamePath     "X:\Path\To\Scrap Mechanic"        # game install
            -WorkshopPath "X:\Path\To\workshop\..."           # workshop mod 2851449097
            -PackageRoot  "Y:\Other\package"                  # if you moved this folder
```

All optional. Defaults to `E:\SteamLibrary\steamapps\common\Scrap Mechanic`. The workshop path is derived from `GamePath` automatically.

## Known limitations

1. **Multiplayer servers with file-integrity checks** may refuse a connection from a modified install.
2. Only English localisation for tool names. Other languages display the UUID. To add a language, edit `Gui/Language/<language>/inventoryDescriptions.json` the same way the English file is patched.
3. Icon registration is **invasive** — the engine's icon lookup queries hardcoded resource names (`ItemIconsSetChallenge0`, etc.) and ignores additional resources with different names, so the only way to add custom icons is to extend the vanilla `IconMapChallenge.xml` and atlas in place. `install.ps1` backs the originals up first and `uninstall.ps1` restores them.

## If something breaks

1. Run `uninstall.ps1` — it restores the game to vanilla.
2. If the `.bak` files are missing (e.g. Steam wiped them during an update), use Steam → right-click the game → *Properties* → *Installed Files* → *Verify integrity of game files*.

## Credits

- **Advanced Tools** mod by **00Fant** — [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2851449097), [YouTube](https://www.youtube.com/c/00FantMod). All tool functionality is theirs; this package only routes around the Challenge-mode loading restriction.
