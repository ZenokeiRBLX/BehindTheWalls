# Signal Maze version 14: the flesh power cord

Status: applied in the game place (`115970043416367`) on December 9, 2026, into `ServerStorage.Maps.SignalMaze` (`FleshCordMesh` 88357444430006). This build exists only in the game place; it has not been copied back to Map Creation.

`flesh-cord-v14.luau` is an edit-mode recipe. It returns a function: load it as a temporary ModuleScript and call it with `"upload"`, `"preview"` or `"apply"`. It needs the version 13 stove to be in the map already.

## What it builds

`FleshCord`, a model beside `Pot_For_Flesh_World` in the stored map: a 59-stud flesh cable, about 3 studs thick, that plugs the stove into the wall.

- The recipe finds the `Stove` part, takes its `RightVector` as the back of the stove, and finds the wall by intersecting a ray with the map's `Collision` boxes. Everything is laid out in the stove's frame, so the cord follows the stove if it is moved or turned, as long as a wall stands 26 to 40 studs behind it.
- The route leaves the back of the stove 1.75 studs up, droops to the floor, runs across it in an S-curve, climbs the wall in the gap between the column and the wall TV, and turns into the wall above the TV. The visible flesh is 1.5 studs behind the collision face, so the cord is sunk into it.
- `Cord` is one skinned mesh (asset 88357444430006, 3551 vertices, 6970 triangles), textured with a darker tinted copy of the maze's `FleshSkin` SurfaceAppearance. Its radius is 1.1 at the stove, where a collar grips the back panel, about 1.55 along the floor, and flares to a socket at the wall. Ring wrinkles, lumps and three spiral veins are modelled into the surface.
- Seven root tendrils spread from the socket across the wall, kept above the TV and clear of the column.
- The mesh has 99 bones:
  - 21 stations along the cord, one every 2.95 studs, each with four `Cord_ss_k` lobe bones on the surface, 90 degrees apart. Moving a station's lobes together moves the cord; moving them apart swells it. Lobe 1 of each station carries `S` (distance from the stove), `Sway` and `Out` (sideways and away from the floor or wall), `Pin` (0 at the ends, 1 where the cord is free) and `Radius`.
  - `Cord_Anchor`, which never moves and holds the root bases.
  - `Root_nn_1` and `Root_nn_2`, the middle and tip of each root, with `Sway` and `Reach`.
- Its attachments are `Glow_1` to `Glow_3` (each with a warm `Light`), `Mouth` at the stove end and `PumpAudio` on the floor run. Its attributes are `Length`, `Stations` and `StationSpacing`.
- `Collision` holds 22 invisible `CordCollision` cylinders along the cord. The mesh itself has no collision and takes no raycasts, because its bounding box fills a quarter of the room. Players walk over the cord.
- The mesh has the `FleshCord` tag and the model has `ModelStreamingMode` Atomic.

## Modes

- `upload` builds the cord as an `EditableMesh` and uploads it with `AssetService:CreateAssetAsync`. Put the returned id in `MESH_ID`.
- `preview` builds `ServerStorage.FleshCord_Preview`, untagged, with copies of the stove and the nearby walls, columns and TVs. Move it into `Workspace` to look at it. It uses the uploaded mesh when `MESH_ID` is set; pass `editable = true` to preview unuploaded geometry.
- `apply` rebuilds `FleshCord` inside the stored map and sets the map's `FleshCordMesh`. Re-running the stove recipe leaves the cord alone.

## Runtime

`src/game/client/Controllers/SignalMazeController.luau` animates every `FleshCord` mesh within `Config.SignalMaze.Cord.Radius` of the camera, every frame.

- Bulges travel from the wall to the stove, as if the wall were feeding it. Each one swells the cord, lifts it off the floor a little, and carries one of the `Glow` lights with it.
- A two-beat throb runs the same way, the free part of the cord writhes sideways and twists, and the root tips wiggle.
- A low `Flesh_Squirm` loop plays from `PumpAudio`, and a squelch plays from `Mouth` each time a bulge reaches the stove.
- The cord follows the nearest `FleshPot` model. While its `Boiling` attribute is false, the bulges shrink to `IdleScale` and slow down, and the lights dim.
