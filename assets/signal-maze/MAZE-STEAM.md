# Signal Maze steam

Status: applied in the game place (`115970043416367`) on December 12, 2026, to `ServerStorage.Maps.SignalMaze` (the Flesh World level, "Channel 228"). Map Creation does not have it.

On December 9 the maze's ground mist was removed because it hazed over the whole floor (the 169 volumes are in `ServerStorage.SignalMaze_MistBackup`; see [VERMIN-V15.md](VERMIN-V15.md)). This pass adds steam back as separate sources: wisps rising off the water, seeps at the foot of the TVs, and vents puffing out of the flesh. The rest of the floor stays clear.

`maze-steam.luau` is an edit-mode recipe. It returns a function: load it as a temporary ModuleScript and call it with `"plan"`, `"preview"`, `"clear"`, `"apply"` or `"revert"`.

- `plan` changes nothing and reports how many spots it found and chose.
- `preview` builds the steam into a copy of the map at `Workspace.LumenPreview.SignalMaze_SteamPreview`, 6000 studs up (`PREVIEW_LIFT`). The copy has no water. Particles only start once the camera is near them, so hold the camera on a spot for a few seconds before capturing.
- `clear` deletes the preview.
- `apply` replaces the map's `Steam` model and sets the map's `SteamSeed` attribute. It does not change `BuildVersion`.
- `revert` deletes the `Steam` model and the `SteamSeed` attribute.

## What it builds

`Steam` is a Model inside the map, so `MapSystem` moves it with the map. It holds one invisible anchored part per source, named `<Kind>_<nn>` with a `SteamKind` attribute, and each part has a `Steam` `ParticleEmitter` using the built-in `smoke_main` texture. The parts have collision, touch and query turned off, so players, rats, rays and pathfinding ignore them.

| Kind | Count | Where | Look |
| --- | --- | --- | --- |
| `Seep` | 18 | On the water 1.2 studs in front of a TV's glass, for TVs whose glass is no more than 10 studs above the water | Rises across the screen and catches its glow. The emitter is 60% of the screen's width, between 2.5 and 6 studs. |
| `Vent` | 12 | Wall faces between TVs, 0.6 studs above the water, 1.2 studs behind the `Collision` face (at the visible flesh) | Puffs out of the flesh, then climbs the wall. |
| `Wisp` | 24 | Cell centres, moved up to 4 studs at random, two thirds of them within 14 studs of a low screen | Thin columns rising about 10 studs off the water and drifting slightly. |

All three use `LightInfluence` 0.4 and `Brightness` 2.5, so they show faintly in the dark and take on the colour of the screens and the flashlight near them. With full `LightInfluence` the steam was invisible in the dark maze.

## Placement

The recipe reads the layout from the map rather than storing positions:

- The grid comes from the `Origin`, `CellSize` and `GridSize` attributes, and the water top is 1.3 studs above the floor (`WATER_TOP`, from `mood-pass.luau`).
- Wall faces come from the `Collision` run boxes named `V<line>_<first>_<last>` and `H<line>_<first>_<last>`. Faces on the outside of the perimeter are skipped. Vent spots are sampled every 4 studs and dropped within 1 stud of a TV.
- Screens are the `BroadcastGlass` parts of every `MonsterTV`.
- No spot is placed within 16 studs of the stove, 12 of `LevelEntry`, 9 of `ExitHole`, 3 of a flesh column, or 4 of the `FleshCord` collision.
- Sources are at least 28 (seeps), 30 (vents) or 32 (wisps) studs from every source chosen before them. Seeps are chosen first, then vents, then wisps.

The choice is seeded (`SEED` 20261213), and the candidates are sorted by position before the seeded shuffle, so the same map always gives the same layout. Moving, adding or removing TVs changes it: run `apply` again after a TV pass so the seeps sit in front of the screens.

## Running it

```lua
-- after lumen load_modules with assets/signal-maze/maze-steam.luau
local recipe = require(workspace.LumenPreview["maze-steam"]["maze-steam"])
print(recipe("plan"))
print(recipe("apply"))
```

Save the game place after `apply`.

## Tuning

`KINDS` holds each kind's emitter size, transparency, lifetime, speed, rate, spread, acceleration, drag, light influence, brightness and `ZOffset` (which keeps particles from clipping into the wall). `outward` pushes seep steam slightly away from the wall. `WISP`, `SEEP` and `VENT` hold the counts, spacing and placement distances, and `CLEAR` the keep-out distances.
