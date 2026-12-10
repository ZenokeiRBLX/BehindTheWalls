# Signal Maze version 13: the boiling flesh pot

Status: applied in the game place (`115970043416367`) on December 9, 2026, into `ServerStorage.Maps.SignalMaze` (`BuildVersion` 13, `FleshPotMesh` 136591987042793). This build exists only in the game place; it has not been copied back to Map Creation.

`flesh-pot-v13.luau` is an edit-mode recipe. It returns a function: load it as a temporary ModuleScript and call it with `"upload"`, `"preview"` or `"apply"`.

## What it builds

`Pot_For_Flesh_World`, the Studio-owned stove and pot model, moved to the middle of the Flesh World map and filled with flesh.

- The source is `Workspace.Pot_For_Flesh_World`, or `ServerStorage.FleshPot_Original` once that backup exists. `apply` removes the Workspace copy after building, so later runs read the backup.
- The stove is scaled by 1.25 and turned to yaw -90, so its oven door faces +Z. Its footprint is centred on the map's `Origin` attribute (147, 54), with the bottom on the `FleshFloor` top at y 0. It stands 5.59 studs tall. The parts are renamed `Stove`, `Burners`, and `Pot.Body`. The pot is 2.6 times as wide and 3.1 times as tall, sits on the burners, and has `Box` collision.
- `Contents.FleshMass` is one skinned mesh (asset 136591987042793, 4681 vertices, 9240 triangles), textured with a tinted copy of the maze's `FleshSkin` SurfaceAppearance. It is a dome of lobes, intestine coils, creases and pits that bulges over the rim and hangs down the pot wall as a skirt with seven drooping tongues. It has 22 `Pot_*` bones (`Core`, five `Inner`, eight `Outer`, eight `Lip`), each with a `Sigma` attribute. Its attachments are 72 `Site`s, 6 `EyeSite`s and seven `DripTip_n`s, each tip carrying a `Drip` emitter. Its attributes are `RimOffset`, `RimRadius`, `LipRadius` and `EdgeY`.
- `Contents.Eye.Ball` is a Creator Store eyeball mesh (15266375179, texture 15266427873). It is 0.5 studs across and sits at the front `EyeSite`. The iris is on the mesh's +Z axis, so the model's `Correction` attribute is a 180 degree yaw. A small `Glint` light rides 0.55 studs in front of the iris so the eye stays readable in the dark map. `Contents.Lids` holds two flesh ellipsoids around it.
- `Contents.Bits` holds a Creator Store jaw mesh (478328728) half sunk at the front right, a femur mesh (16593126598, untextured, bone coloured) leaning out at 40 degrees, a flesh `Shred` under each, and four yellow `Fat_n` globules.
- `Contents.Gut_1` and `Gut_2` are loops of `Joint_nn` balls and `Segment_nn` cylinders that run from inside the mass, over the lip, and hang down the pot wall. Their attributes are `StartAngle`, `EndAngle`, `Depth`, `Radius` and `Segments`.
- `Fx` holds three parts:
  - `Anchor`, at the rim. It carries three attachments:
    - `BoilAudio`.
    - `Spatter`, with burst-only `Spatter` and `Puff` emitters.
    - `HeatLight`, a warm `Heat` light 2.4 studs above the rim. In the dark map the flesh is otherwise a silhouette, because the burner light sits below the pot.
  - `Steam`, a box emitter above the flesh.
  - `Flames`, a blue-to-orange ring of burner fire on the cooktop. It has an orange `Glow` light, which casts no shadows so it rims the stove, and a `BurnerAudio` attachment.
- The model has `Boiling = true`, `ModelStreamingMode` Atomic and the `FleshPot` tag.
- `SoundService` gains eight templates:
  - `Pot_Boil`, `Pot_Bloops` and `Stove_Burner`: loops, with playback regions.
  - `Pot_Pop_1` to `Pot_Pop_4` and `Pot_Spurt`: one-shots.

## Modes

- `upload` builds the mass as an `EditableMesh` and uploads it with `AssetService:CreateAssetAsync`. Put the returned id in `MESH_ID`.
- `preview` builds the model as `Workspace.FleshPot_Preview` at `options.floor`/`options.yaw`, untagged. It uses the uploaded mesh when `MESH_ID` is set; pass `editable = true` to preview unuploaded geometry.
- `apply` rebuilds `Pot_For_Flesh_World` inside the stored map and sets the map's `BuildVersion` and `FleshPotMesh`.

## Runtime

The stove is taller than a player (5.59 studs, rim at about 6.3), so players see the flesh heaving over the rim from below, and look into the pot by jumping or from a distance.

`src/game/client/Controllers/FleshPotController.luau` animates every `FleshPot` model within `Config.FleshPot.Radius` of the camera.

- The mass swirls slowly around the pot axis. Its bones heave, boil, squirm and sag over the lip.
- Every few seconds one centre bone surges up and bursts with spatter, a puff of steam, and `Pot_Spurt` or a squelch.
- Local blisters swell on random `Site`s and pop with spatter and a `Pot_Pop_n`.
- The bits ride the surface through the same bone weights and bob and tilt.
- The eye tracks the camera within a cone, with saccades and blinks. It sinks every 14 to 26 seconds and resurfaces at the `EyeSite` facing the viewer.
- The guts sway, and a bulge travels along them.
- The `Boiling` attribute fades the flames, glow, heat light, steam, drips, boiling loops and motion. Setting it to false (turning off the stove) leaves the flesh squirming slowly in a quiet pot.
