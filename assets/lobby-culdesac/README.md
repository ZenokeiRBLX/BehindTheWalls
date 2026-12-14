# Lobby cul-de-sac

`culdesac-v1.luau` is an edit-mode recipe for the lobby place (`118916171408858`). It rebuilds the cul-de-sac at the far end of the street: a sidewalk that is mirror-symmetric about the street axis, curved round the end, and a straight row of five party pads in front of the curve. The map is Studio-owned, so save or publish the lobby place after running it.

## Running it

Load the module into the lobby Studio (for example with Lumen `load_modules`) and call it in edit mode:

```lua
local recipe = require(path.to["culdesac-v1"])
print(recipe("plan"))
print(recipe("apply"))
print(recipe("revert"))
```

Every mode returns a JSON report. Its `state` field says whether the backup exists and which pieces are generated, and gives each street lamp's position.

- `plan` changes nothing.
- `apply` keeps the originals in `ServerStorage.LobbyCulDeSac_Backup` the first time it runs, then clears everything it generated before and builds it again, so it is safe to run again after changing a constant.
- `revert` deletes everything generated, puts the originals back, moves the four lamps back to where they were, pastes the saved terrain back, and deletes the backup.

Everything the recipe creates carries the `CulDeSac` attribute.

## Layout

All measurements come from the original map. The street axis is x = -2.335, the curb faces are 36.235 studs either side of it, and the cul-de-sac is a half circle centred at z = -69.5. The road surface (`Map.Lobby.Base`) is at y = -5.87.

- **Sidewalk** (`Map.Lobby.Sidewalk`): four rows, each mirrored left to right with panel colours that vary slightly but symmetrically: a gutter, a curb, and two rows of walk panels. Along the sides they are boxes from z = -69.5 to the near corners (16 panels). Round the end they are 14 panels of 3 flat facets each. Every facet is an exact trapezoid built from a `Part` and two `WedgePart`s, not a CSG union: GeometryService unions of off-centre sectors came back with their CFrame on the circle's centre. Across the near end there is a strip of 10 panels.
- **Pads** (`Workspace.Portal`, `Portal_1` to `Portal_5`): a straight row at z = -73, 14.5 studs apart and centred on the axis. Each hole is 6 studs across (`HOLE_RADIUS` 3) inside a ring of posts 5.3 studs out (`POST_RADIUS`), sized so the outer pads' `BORDER` walls stay just inside the curved barrier. The pads on the left are exact mirror images of the ones on the right. Each pad has:
  - an open manhole shaft with a brick lining, a thin rim in the road's own material (read from the backed-up `Base`), rusty rungs, and a glowing white floor;
  - a white `PointLight` inside the shaft and a `Spill` light just under the mouth that lights the barricade from below;
  - a faint `Beam` column from 13 studs up all the way down to the glowing floor, exactly as wide as the hole where it passes the road, with its texture flowing down into it (`Attachment0` is the top). The lights (`HOLE_LIGHT_*`, `SPILL_*`), the glowing floor, and the beam are kept dim, and there are no particles;
  - rocks, pebbles, and cracks round the rim, and the manhole cover thrown out behind the barricade, propped on a rock. The rocks and pebbles are scaled copies of the map's own slate rocks in `Map.Rocks` (up to `ROCK_KINDS` shapes), or plain slate parts if that folder is missing;
  - seven dark metal posts in the street lamps' colour, each with a cast foot, a collar, and a ball cap, carrying crime-scene tape (one strand broken). The eighth spot, facing the spawn, has no post and no tape on either side, so players can walk in. The original "DO NOT GO NEAR" sign is on the front-left post as seen from the spawn (the same side on every pad), facing the spawn.
- **Pad parts `PartySystem` uses:** the eight invisible `BORDER` walls (direct children, touching one joins the party), the `Keep` walls named `Non-Border`, the invisible walkable `Floor` over the hole, and the `TELEPORT` part with the original `billboardGui` cloned onto it.
- **Base and terrain:** the Base is the original cloned with the five shafts subtracted. The terrain under the road is cleared voxel by voxel around each shaft, `CARVE_RADIUS` (2.4 studs past the shaft) out, so smooth terrain from the next voxel cannot bulge into the hole. The terrain region around the pads is saved as `TerrainCopy` in the backup first, and each `apply` pastes the old copy back before taking a new one.
- **Plaza** (`Map.Lobby.CulDeSacPlaza`): cracks running out from each pad toward the spawn and toward the curve. Every crack stops 1.2 studs inside the gutter.
- **Barrier:** the straight invisible far wall across the bulb (`Terrain.BARRIERS`, z = -84.2) is replaced by 18 curved segments along the curb. Players can now use the whole cul-de-sac but not the sidewalk, as on the straight part of the street.
- **Lamps:** the four street lamps nearest the end move to mirrored spots: two on the curve at ±54 degrees and two on the side sidewalks. Each lamp's original pivot is kept in its `CulDeSacPivot` attribute.

`PartySystem` places party members on a ring of radius 4 (`MEMBER_RING_RADIUS`) round the pad centre, facing the hole, which keeps them inside the `Keep` walls.
