# Saferoom (version 1)

`saferoom-v1.luau` is an edit-mode recipe for the game place (`115970043416367`). It furnishes the Studio-owned `Workspace.Saferoom` flesh room for the Flesh World level, and it turns two maze TVs into the doors that lead to it.

## What it builds

Everything goes into a `Furnishings` model inside `Workspace.Saferoom`. The recipe measures the room from its six flesh wall meshes, which `src/client/Modules/FleshSurface.luau` must know. The far back wall is the room's -Z side.

- `Couch`: a skinned flesh couch (`Flesh` MeshPart, 14 `Couch_*` bones) set against the back wall, with a `CouchAudio` attachment and the `Breathing` attribute.
- `Nightstand`: a wooden nightstand with flesh growths on its legs, to the right of the couch.
- `Lamp`: sits on the nightstand. It has a skinned flesh base (`Flesh`, bones `Lamp_Base` and `Lamp_Collar`), a femur `Stem`, an emissive flesh `Shade` (bones `Lamp_Shade_1..4` and `Lamp_Shade_Top`), and a Neon `Bulb` with `Glow` and `Fill` lights. It has the `Lit` attribute.
- `ExitTv` on a `TvStand`: a white-screen, white-static TV in front of the couch, facing it. It is tagged `SaferoomExit` and `SaferoomScreen`.
- `Arrival`: an invisible marker between the TV and the couch, facing the couch. Players arrive here.
- `BrokenTv`: a TV in the back-left corner, smashed with a claw hammer. It has a holed and cracked screen, edge and floor shards, a `Hole` attachment (with `Sparks`, `Smoke`, `DyingLight`, and `SparkLight`), and the `Broken` attribute.
- `Eyes`: about 27 large `Eye_NN` models, up to about 5.6 studs across, set into the walls and ceiling. Each has a `Ball`, a `Socket`, an `UpperLid`, a `LowerLid`, and an optional `Glint` light. Each one stores its wall (the `Wall` ObjectValue) and its surface point (the `Side`, `At`, `Up`, `Radius`, `Embed`, and `Correction` attributes).
- `RoomLight`: an invisible part under the ceiling with a soft, shadowless `Fill` light that lifts the whole room.
- `Collision`: invisible floor, ceiling, wall, and furniture colliders.

The recipe also does the following:

- Tags the room `Saferoom` and its walls `SignalMazeFlesh`.
- Sets the room's streaming mode to Atomic.
- Sets the `BuildVersion` and `FloorHeight` attributes.

In `ServerStorage.Maps.SignalMaze`, the recipe picks two `EmbeddedTVs` (far from the entry and the stove) and turns each one into a door:

1. It takes the `MonsterTV` tag off, so the monster, quests, hammer, and flies all ignore it.
2. It tags the TV `SaferoomDoor` and `SaferoomScreen`.
3. It whitens the screen.
4. It moves the TV into a `SaferoomDoors` model.

## Modes

- `plan`: changes nothing. It reports the room measurements and mesh sizes, and which doors it would pick.
- `preview`: builds a furnished copy in `Workspace.LumenPreview.Saferoom_Preview`, 5200 studs up. It uses meshes that are not uploaded yet.
- `upload`: uploads the `Couch`, `LampBase`, and `LampShade` meshes and returns their asset ids. Put them in `MESH_IDS` at the top of the recipe.
- `apply`: keeps the untouched room as `ServerStorage.Saferoom_Original` and the untouched door TVs in `ServerStorage.Saferoom_DoorBackup`, then furnishes the room and converts the doors. It refuses to run while `MESH_IDS` is empty.
- `revert`: restores the room and the door TVs from those backups.

To run a mode, load the recipe with lumen `load_modules`, then call `require(workspace.LumenPreview.<label>["saferoom-v1"])("<mode>")` in edit mode.

## Runtime

- `SaferoomSystem` (server):
  - When the server starts, it moves `Workspace.Saferoom` to `ServerStorage`, so the room never floats over the neighborhood.
  - It places a copy at the active Flesh World level's `Origin` plus `Config.Saferoom.Offset`, in `Workspace.Maps`.
  - It puts `Enter` prompts on the door TVs and a `Go back` prompt on the exit TV.
- `SaferoomController` (client) does the following:
  - Animates the couch, the lamp, the eyes, the broken TV, and every `SaferoomScreen`.
  - Plays the white-static transition when a player goes through a TV.

Settings are in `Config.Saferoom`.
