# Signal Maze version 16: no dead ends

Status: applied in the game place (`115970043416367`) on December 9, 2026, to `ServerStorage.Maps.SignalMaze` (`BuildVersion` 16). This build exists only in the game place; Map Creation still has version 12.

The maze had seven dead-end cells and 20 corridors with only one way in or out. One of the dead ends was the landing cell under the entry shaft: players dropped into a five-cell TV hall that had only one exit, so the monster could trap them as soon as they arrived. This pass opens walls until every corridor is part of a loop.

`braid-v16.luau` is an edit-mode recipe. It returns a function: load it as a temporary ModuleScript and call it with `"plan"`, `"preview"` or `"apply"`.

## How it picks the walls

The recipe reads the 13 by 13 cell grid from the names of the `Collision` run boxes (`V<line>_<first>_<last>` and `H<line>_<first>_<last>`). It treats each cell as a node and each missing wall as a link, then repeats two passes.

1. **Bridges.** A bridge is a link whose removal cuts the maze in two, so the cells beyond it have only one way out. While any bridge remains, the recipe takes the one with the smallest cut-off side (a dead end first) and opens a wall between that side and the rest. It picks the wall that makes the longest loop, minus a cost. Every dead end was handled at its own cell.
2. **Shortcuts.** It then opens walls whose two sides are more than 10 cells apart on foot (`SHORTCUT_LOOP`, at most `SHORTCUT_BUDGET` walls), longest detour first.

The cost of opening a wall is the TVs it would remove (small 0.5, medium 1, large 2, giant 4) plus 2 when it would cut a two-cell flesh wall in half. Each cost point counts as 3 cells of loop length. The perimeter can never be opened, and nor can any wall within 8 studs of the flesh cord's collision.

## Result

Eleven walls were opened:

| Wall | Why | Loop it makes (cells) |
|---|---|---|
| `V6_12` | the landing cell under the shaft, west side | 24 |
| `V8_0` | dead end at (8, 0) | 4 |
| `V6_2` | dead end at (5, 2) | 6 |
| `V5_4` | dead end at (5, 4) | 10 |
| `V1_8` | dead end at (0, 8) | 4 |
| `H4_1` | dead end at (1, 3) | 22 |
| `H8_7` | dead end at (7, 8) | 12 |
| `V3_8` | shortcut | 16 |
| `H6_2` | shortcut | 14 |
| `V7_12` | shortcut: the landing cell's east side | 14 |
| `H6_10` | shortcut | 12 |

The landing cell now has three exits: up the hall, west and east. Before the pass there were 7 dead ends and 20 bridges; after it there are none of either.

## What it changes for each opened wall

- **Collision.** The run box is split into the remaining pieces, which are renamed to match (for example `V3_7_11` becomes `V3_7_7` and `V3_9_11`). 11 boxes were split into 9.
- **Flesh.** A one-cell wall mesh on the opening is deleted. A two-cell mesh is deleted and its other half is rebuilt as a one-cell mesh: a copy of an existing one-cell wall, set on the same plane and in the same colour, 6% thinner, with its bones posed sideways only (no depth offset). That keeps the surface behind the glass of any TV still on that face. 11 meshes were removed and 3 shortened (`FleshWall_254` to `256`, which carry a `ShortenedFrom` attribute).
- **TVs.** Every TV named for the opened wall, on both faces and including the upper TVs, is deleted with its light. 26 were removed.
- **Columns.** A vertex that becomes a wall end, corner or T-junction without a column gets a copy of `FleshColumn_001` at a 30 to 60 degree yaw and an 8.5-stud `Column_Collision` box. A vertex left with no wall loses its column. 6 were added and 2 removed.
- **TVs beside a new column.** A TV must end at least 4.55 studs from a new column. A TV that reaches closer slides up to 3 studs along the wall if there is room, otherwise shrinks in 10% steps down to half size, and is deleted if neither works. One TV moved: `G267_V6_11_Upper` slid 1.78 studs. A TV that moves or shrinks has its `MonsterSpawn` attachment, `ScreenSize`, `TvScale`, `SizeClass` and light range updated.

The map now has 344 `MonsterTV` screens (including the three in the shaft), 358 lights and 1,378 parts. Its `Openings` attribute lists the opened walls, and `BraidSeed` is 20261209.

## Modes

- `plan` changes nothing. It returns the maze before and after as text, the dead ends and bridge counts, the chosen walls, and any mismatch between the collision runs, the wall meshes and the TV names. Pass `{ shortcutLoop = n, shortcutBudget = m }` to try other shortcut settings.
- `preview` builds the result from a copy as `Workspace.LumenPreview.SignalMaze_V16Preview`, lifted 3,000 studs, without the ceiling or the terrain region, for overhead screenshots.
- `apply` saves the version 15 map to `ServerStorage.SignalMaze_V16Backup` (tags kept, so it can be moved straight back) and rebuilds `ServerStorage.Maps.SignalMaze`. Running `apply` again rebuilds from that backup, so the recipe can be rerun after changing its settings.

The backup keeps its CollectionService tags. That is safe because `MonsterSystem` only uses TVs inside the active level, and the client controllers never see `ServerStorage`.

## Verification

- `plan` and `apply` both reported no dead ends, no bridges, no unresolved bridges and no anomalies.
- The live map was read back from its collision boxes: no dead ends, and no TV left on an opened wall.
- On the preview copy, `PathfindingService` with the monster's agent radius (3) and with a radius of 2 crossed every opening in a straight 24-stud path, and an overlap check found no colliding part in any opening. From the landing cell, paths reached 167 of the 169 cell centres. The two misses were the centre of the court, where the stove stands, and the landing cell itself.

## Reverting

Delete `ServerStorage.Maps.SignalMaze` and move `ServerStorage.SignalMaze_V16Backup.SignalMaze` back into `ServerStorage.Maps`.
