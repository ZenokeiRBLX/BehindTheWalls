# Signal Maze version 17: TV size cap

Status: applied in the game place (`115970043416367`) on December 10, 2026, to `ServerStorage.Maps.SignalMaze` (`BuildVersion` 17). Map Creation still has version 12.

The version 12 size pass ([V12.md](V12.md)) let a few TVs grow to more than twice their size. The worst were on the far perimeter wall (`H13`): 22, 21 and 18 studs wide, about four times a player's height, in a corridor only about 16 studs deep. Before version 12, no TV was wider than 12 studs.

`tv-cap-v17.luau` is an edit-mode recipe. It returns a function: load it as a temporary ModuleScript and call it with `"plan"`, `"preview"`, `"apply"` or `"revert"`.

## What it does

- Every `MonsterTV` in the map wider than 12 studs (`MAX_WIDTH`, housing width) is scaled down to a width between 9 and 12 studs (`MIN_WIDTH` to `MAX_WIDTH`). Each TV's width comes from a random number seeded by its name, so the shrunk TVs are not all the same size and reruns give the same result. TVs at 12 studs or narrower are not touched. The entry shaft TVs are skipped.
- The housing bottom height and the TV's position along the wall are kept. The glass is moved back toward the wall to match the new size: version 12 pushed TVs up to 1.4 studs out of the wall as they grew (`PUSH_PER_SCALE`, `MAX_PUSH`), and this pass uses the push for the new size, measured from the `BasePivot` plane. Shrinking only reduces each TV's footprint, so it cannot create new overlaps.
- As in version 12, the `MonsterSpawn` attachment goes back 2.5 studs in front of the glass, `ScreenSize`, `TvScale` and `SizeClass` are updated, and the screen light is recomputed (brightness from `BaseLightBrightness` times the square root of the size factor, range 9 plus 2.2 per stud of screen width).
- Each changed TV keeps what it had before in `CapFrom*` attributes (pivot, scale, `TvScale`, `SizeClass`, `ScreenSize`, the spawn position and the light's brightness and range). `apply` restores from them first, so it can be rerun with other settings, and `revert` puts every TV back. The map's `CapFromBuildVersion` holds the previous `BuildVersion`.

## Result

20 of the 337 wall TVs were shrunk. The widest TV is now 12.0 studs, and the median width is still 8.0.

| TV | Before | After |
|---|---|---|
| `G148_H13_2` | 22.1 | 10.5 |
| `G156_H13_8` | 21.2 | 9.8 |
| `G151_H13_4` | 18.2 | 10.3 |
| `G003_H0_1` | 16.3 | 12.0 |
| `G137_H12_1_Upper` | 16.1 | 11.1 |
| `G019_H0_12` | 14.8 | 11.8 |
| `G175_V0_10` | 14.4 | 11.9 |
| `G170_V0_6` | 13.8 | 11.3 |
| `G149_H13_3` | 13.5 | 11.0 |
| `G043_H2_9_Upper` | 13.3 | 10.4 |
| `G074_H5_9` | 13.2 | 9.2 |
| `G008_H0_5` | 13.2 | 12.0 |
| `G310_V9_9` | 12.6 | 9.0 |
| `G128_H10_1` | 12.5 | 11.7 |
| `G218_V3_9_Upper` | 12.4 | 12.0 |
| `G176_V0_11` | 12.4 | 9.2 |
| `G017_H0_11` | 12.4 | 9.6 |
| `G349_V13_3` | 12.3 | 9.8 |
| `G146_H13_0` | 12.1 | 10.7 |
| `G360_V13_10_Upper` | 12.1 | 11.0 |

On a preview copy, the distance from each shrunk TV's glass back to the `Collision` wall was 0.03 to 1.65 studs, the same range as the TVs that were not changed.

## Modes

- `plan` changes nothing. It lists each TV that would be shrunk, with its width before and after.
- `preview` copies the map into `Workspace.LumenPreview.SignalMaze_V17Preview`, 3,000 studs up, without the ceiling or the terrain region, and shrinks the copy.
- `apply` shrinks the TVs in `ServerStorage.Maps.SignalMaze` and sets `BuildVersion` 17, `TvMaxWidth` and `TvCapSeed`.
- `revert` restores every TV that has `CapFrom*` attributes and the previous `BuildVersion`.

Pass `{ maxWidth = n, minWidth = m }` to `plan`, `preview` or `apply` to use a different cap.
