# Ice_peak (prototype)

Winter mod for Minetest / Luanti. Needs `default` (optional). All textures are real PNG files,
so no texture modifiers are used.

## Biomes
- **Ice Hood** - icy dirt+grass, ice / ice bricks / crystal, blue-pink glowing tree (.mts), icy grass + flowers, ice spires.
- **Snow Shine** - snowy grass, snow + packed snow, frozen tree (.mts), snow drifts, frozen bush / fern / tuft.

## Environments
- **Ice Hood** - day or night: random ice strikes (bolt, flash, crystals + ice left behind).
  Night: pitch-dark (no moon/stars), leaves + flowers + grass glow, firefly particles around them.
- **Snow Shine** - night: snowy rain + big flakes + a dense shiny star sky.

## Commands
| command | priv | what |
|---|---|---|
| `/icepeak_find <biome>` | - | find nearest natural biome |
| `/icepeak_tp <biome>` | teleport | teleport to nearest natural biome |
| `/icepeak_spawn <biome> [r]` | server | build an instant patch (trees, flora) around you |
| `/icepeak_strike` | server | trigger an ice strike |
| `/icepeak_time <day\|night>` | settime | test night effects |

`<biome>` = `ice_hood` or `snow_shine`.

Natural biomes only generate in NEW chunks (explore fresh terrain or a new world).
Regenerate assets: `python3 build_assets.py` (needs Pillow).

## Bosses
- **Ice Hood Queen** (Ice Hood arena only, rare). Icy Strike (lightning that freezes you), Icy Peak (ice needle rain),
  Icy Knock (sword melee). Ability cut scenes hide your GUI, add letterbox bars, a title card and a frost tint.
- **Snowy Warden** (Snow Shine, rare). Ground Showdown (earthquake - jump to dodge), Frost Bite (freezing breath),
  Frost Smash (melee). No cut scenes.
- Arena: `ice_hood_arena.mts`, generated rarely in new Ice Hood chunks. The queen only spawns at its altar.

| command | what |
|---|---|
| `/icepeak_arena` | build the arena around you (floor = block under your feet) |
| `/icepeak_queen` / `/icepeak_warden` | spawn a boss in front of you |
| `/icepeak_boss_clear` | remove bosses and needles |

If the bosses look 10x too small or too big, set `ice_peak_mesh_unit` to 1 or 10.


## Reworked edition
All PNG assets have a 2x pixel-art upscale with subtle cool-toned shading; original alpha and boss UV layout are preserved. The arena is now a 57-node circular ice amphitheatre with concentric floor bands, raised rim, crystal pillars and a central queen altar. The command and natural generation use the new procedural arena. Arena placement clears blocks in its square footprint up to 15 nodes above the floor, so back up your world before testing. Existing generated arenas are not automatically changed. Use /icepeak_arena with server privilege in a suitable open area. No in-engine testing was available.
