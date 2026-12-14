# Saferoom (version 1)

`saferoom-v1.luau` is an edit-mode recipe for the game place (`115970043416367`). It furnishes the Studio-owned `Workspace.Saferoom` flesh room for the Flesh World level. The doors that lead to it are picked at random by `SaferoomSystem` each server, not by the recipe.

## What it builds

Everything goes into a `Furnishings` model inside `Workspace.Saferoom`. The recipe measures the room from its six flesh wall meshes, which `src/client/Modules/FleshSurface.luau` must know. The far back wall is the room's -Z side.

- `Couch`: a skinned flesh couch (`Flesh` MeshPart, 14 `Couch_*` bones) set against the back wall, with a `CouchAudio` attachment and the `Breathing` attribute.
- `Nightstand`: a wooden nightstand with flesh growths on its legs, to the right of the couch.
- `Lamp`: sits on the nightstand. It has a skinned flesh base (`Flesh`, bones `Lamp_Base` and `Lamp_Collar`), a femur `Stem`, an emissive flesh `Shade` (bones `Lamp_Shade_1..4` and `Lamp_Shade_Top`), and a Neon `Bulb` with `Glow` and `Fill` lights. It has the `Lit` attribute.
- `ExitTv` on a `TvStand`: a white-screen, white-static TV in front of the couch, facing it. It is tagged `SaferoomExit` and `SaferoomScreen`.
- `Arrival`: an invisible marker between the TV and the couch, facing the couch. Players arrive here.
- `BrokenTv`: a TV in the back-left corner, smashed with a claw hammer. It has a holed and cracked screen, edge and floor shards, a `Hole` attachment (with `Sparks`, `Smoke`, `DyingLight`, and `SparkLight`), and the `Broken` attribute.
- `Eyes`: about 27 large `Eye_NN` models, up to about 5.6 studs across, set into the walls and ceiling. Each has a `Ball`, a `Socket`, an `UpperLid`, a `LowerLid`, and an optional `Glint` light. Each one stores its wall (the `Wall` ObjectValue) and its surface point (the `Side`, `At`, `Up`, `Radius`, `Embed`, and `Correction` attributes). Run `eyelids-v2.luau` afterwards to replace the plain lids (see below).
- `RoomLight`: an invisible part under the ceiling with a soft, shadowless `Fill` light that lifts the whole room.
- `Collision`: invisible floor, ceiling, wall, and furniture colliders.

The recipe also does the following:

- Tags the room `Saferoom` and its walls `SignalMazeFlesh`.
- Sets the room's streaming mode to Atomic.
- Sets the `BuildVersion` and `FloorHeight` attributes.

Earlier versions of the recipe turned two fixed `EmbeddedTVs` of `ServerStorage.Maps.SignalMaze` into doors and kept the originals in `ServerStorage.Saferoom_DoorBackup`. Both `apply` and `revert` now put those TVs back, so every maze TV stays an ordinary `MonsterTV` in the stored map.

## Modes

- `plan`: changes nothing. It reports the room measurements and mesh sizes.
- `preview`: builds a furnished copy in `Workspace.LumenPreview.Saferoom_Preview`, 5200 studs up. It uses meshes that are not uploaded yet.
- `upload`: uploads the `Couch`, `LampBase`, and `LampShade` meshes and returns their asset ids. Put them in `MESH_IDS` at the top of the recipe.
- `apply`: keeps the untouched room as `ServerStorage.Saferoom_Original`, furnishes the room, and puts back any fixed door TVs from `ServerStorage.Saferoom_DoorBackup`. It refuses to run while `MESH_IDS` is empty.
- `revert`: restores the room from `Saferoom_Original` (into `Workspace`, even when the furnished room is missing) and any fixed door TVs from their backup.

To run a mode, load the recipe with lumen `load_modules`, then call `require(workspace.LumenPreview.<label>["saferoom-v1"])("<mode>")` in edit mode.

## Eyelids (version 2)

`eyelids-v2.luau` is a second edit-mode recipe for the game place. It replaces the plain sphere lids of every eye in `Workspace.Saferoom.Furnishings.Eyes` with realistic ones and changes nothing else. Run it again after any `saferoom-v1.luau` `apply`, since that rebuilds the eyes with the version 1 lids.

Each eye gets three parts. All of them are generated at a unit eye radius, uploaded once, and scaled by the eye's `Radius`:

- `Socket`: a mound of the room's `FleshSkin` texture. Its lower edge sinks into the wall, so it blends in. Its inner edge folds over the upper lid like the skin under a brow, and the lid slides out from under that fold when it closes.
- `Lids`: one skinned mesh for both lids. It uses the Salt material in a skin colour and has the following:
  - a thick, rounded margin
  - an almond opening with a rounder inner corner
  - a slight bulge over the lid plate
  - a pink caruncle in the inner corner
- `Lashes`: a skinned mesh of tapered, curling lashes. The upper lashes are longer and grow in three rows, and the lower lashes are short and grow in two.

`Lids` and `Lashes` share the bones `LidRoot`, `LidU1..3`, and `LidL1..3`, all at the centre of the ball. Each vertex is weighted by how far its column of the lid has to travel to reach the closed seam. Turning `LidUk` by `k/3` of the upper lid's angle around the eye's X axis (and `LidLk` likewise for the lower lid) therefore closes both lids exactly onto the seam while the corners stay put. Each eye stores `UpperLidDegrees`, `LowerLidDegrees`, `LidSteps`, and `EyelidVersion`, and gets a small random roll about its own axis so the eyes do not all match.

Modes:

- `plan`: changes nothing. It reports the mesh sizes and the number of eyes.
- `preview`: builds a test wall of eyes in `Workspace.LumenPreview.Eyelids_Preview`, in open, half-closed, closed, and looking-down poses. It uses meshes that are not uploaded yet, unless you pass `uploaded = true`. With `room = true`, it upgrades a copy of the furnished room instead. `skin`, `wallMaterial`, `wallVariant`, `wallColor`, `lightScale`, and `lightColor` tune the test wall.
- `pose`: sets the lid bones of the preview (or of `target`) to `closed`, with optional `upper` and `lower` offsets in radians.
- `upload`: uploads the `Socket`, `Lids`, and `Lashes` meshes and returns their ids for `MESH_IDS`. Those ids are already filled in.
- `apply`: keeps the version 1 `Eyes` model as `ServerStorage.Saferoom_EyelidBackup`, then upgrades every eye.
- `revert`: puts that backup back.

## Runtime

- `SaferoomSystem` (server):
  - When the server starts, it moves `Workspace.Saferoom` to `ServerStorage`, so the room never floats over the neighborhood.
  - It places a copy at the active Flesh World level's `Origin` plus `Config.Saferoom.Offset`, in `Workspace.Maps`.
  - It picks `Config.Saferoom.Doors.Count` random maze TVs as doors each server (usable screens far from the entry, the stove, and the exit hole, spaced apart), takes the `MonsterTV` tag off them, whitens their screens, and moves them into a `SaferoomDoors` model.
  - It puts `Enter` prompts on the door TVs and a `Go back` prompt on the exit TV, low on each screen (`Prompt.Height` above the floor, drawn `Prompt.Lift` above that).
- `SaferoomController` (client) does the following:
  - Animates the couch, the lamp, the eyes, the broken TV, and every `SaferoomScreen`. For eyes with a rigged `Lids` mesh, it drives the lid bones: blinks that close fast and open slowly, some that stop short, lids that follow the gaze up and down, a resting droop that differs per eye, and a slight widening when the player comes close.
  - Plays the white-static transition when a player goes through a TV.

Settings are in `Config.Saferoom`.
