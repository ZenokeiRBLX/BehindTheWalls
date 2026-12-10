# Signal Maze version 15: flesh rats, flies and flake debris

Status: applied in the game place (`115970043416367`) on December 9, 2026, into `ServerStorage.Maps.SignalMaze` (`FleshRatMesh` 122629479736435, `BuildVersion` 15). This build exists only in the game place; it has not been copied back to Map Creation.

`vermin-v15.luau` is an edit-mode recipe. It returns a function: load it as a temporary ModuleScript and call it with `"upload"`, `"preview"` or `"apply"`. `v15-textures.py` generates the two textures in `v15/`.

## What it builds

- `ReplicatedStorage.Assets.Vermin.FleshRat`, the template every client clones. It is one skinned `MeshPart` (asset 122629479736435, 1371 vertices, 2636 triangles, about 0.9 by 1.1 by 4.8 studs with the tail), modelled nose toward -Z with its feet at y 0: a lumpy body with a spine ridge and ribs, a long tapered tail, four legs, two dark eyes and two torn ears. It wears a paler tinted copy of the maze's `FleshSkin` SurfaceAppearance.
- The rat has 19 nested bones: `Root`, `Spine`, `Chest`, `Neck` and `Head` along the body, `Tail1` to `Tail6`, and two bones per leg (`FL1`/`FL2`, `FR1`/`FR2` under `Chest`, `BL1`/`BL2`, `BR1`/`BR2` under `Root`). `CreateMeshPartAsync` does not create `Bone` instances, so the recipe adds them by name. The part's `PivotOffset` puts its pivot between the feet, and the `CenterOffset` attribute holds the offset from that point to the centre of the bounding box.
- The map gets the `VerminHabitat` tag, which is what switches the runtime on.
- Eleven `SoundService` templates from the ProSoundEffects library: `Rat_Squeak_1` to `Rat_Squeak_4`, `Rat_Splash_1` to `Rat_Splash_3`, `Fly_Buzz` (looped) and `Fly_Pass_1` to `Fly_Pass_3`.
- The flies have no asset. The controller builds each one from two parts.

## Mood particles

The version 8 `MoodFX` volumes had two emitters that read as smoke and floating dust.

- Every `Motes` emitter (85 of them) is replaced by a `Flakes` emitter. It uses `v15/flake-flipbook.png` (`rbxassetid://106712121012074`), an 8 by 8 flipbook of a ragged flake of skin turning over once, with a hole in it and a glint as it faces the light. Flakes are lit by the scene (`LightInfluence` 1, `LightEmission` 0), so they only show in a screen's glow or the flashlight beam. `Rate` is 0.5 a volume, down from 2.
- `GroundMist` was turned down to `Rate` 0.3 with a peak transparency of 0.91. It was then removed outright: the 169 `Mist_*` volumes are kept in `ServerStorage.SignalMaze_MistBackup`. Move them back under `MoodFX` and run `apply` to get the subtle version.

To revert, the old `Motes` values were the `smoke_main` texture, `Rate` 2, `Lifetime` 8 to 12, `Size` 0.12 to 0.2 and `Transparency` 0.2; the old `GroundMist` values were `Rate` 0.9 and a transparency of 0.8 to 0.83.

## Modes

- `upload` builds the rat as an `EditableMesh` and uploads it with `AssetService:CreateAssetAsync`. Put the returned id in `MESH_ID`.
- `preview` builds `ServerStorage.Vermin_Preview` holding one rat. Move it into `Workspace` to look at it. It uses the uploaded mesh when `MESH_ID` is set; pass `editable = true` to preview unuploaded geometry.
- `apply` rebuilds the rat template, retunes `MoodFX` (pass `mood = false` to skip that), creates any missing sounds, tags the map and sets its `FleshRatMesh` and `BuildVersion` attributes.

## Runtime

`src/game/client/Controllers/VerminController.luau`, tuned by `Config.Vermin`, runs on each client while its camera is inside a tagged map. Nothing is replicated and nothing has collision; every part is anchored and moved with `Workspace:BulkMoveTo`.

The level is flooded 1.3 studs deep, so the rats swim. On a dry floor the same code makes them run.

- Up to `Rats.Count` rats live around the player. Each one surfaces `SpawnRadius` studs away, sometimes with one or two followers, and dives back under when its `Lifetime` is over or it drifts past `DespawnRadius`.
- They wander, stop to sniff and look around, and steer round the walls with a forward ray and two whisker rays against the map's `Collision` boxes.
- A player within `Flee.PlayerRadius`, or a monster out of its TV within `Flee.MonsterRadius`, makes a rat squeak and bolt at `Speeds.Flee`. A cornered rat dives.
- The body is posed through `Bone.Transform`: a swimming wave down the spine, a steadied head, a tail that trails and swings into turns, and paddling legs. Ripple rings (`v15/ripple-ring.png`, `rbxassetid://111198255504110`) spread from a swimming rat, and a dive or surfacing throws a small splash with a `Rat_Splash` sound.
- Flies gather in swarms: one over every `FleshPot` and one at about every fourth TV, the `MaxSwarms` nearest within `Flies.Radius`. Each swarm has a positional `Fly_Buzz` loop. Flies at a screen land on the glass, crawl in short steps and take off again.
- Every so often a single fly crosses close past the camera with a `Fly_Pass` sound.

## Wall climbing (December 10, 2026)

The rats were made smaller (`Rats.Scale` 0.4 to 0.7, down from 0.55 to 0.95) and now run up the flesh walls. Nothing in the map changed for this.

- A roaming rat heading at a wall, a fleeing rat, or a follower whose leader climbs, swims to the base of the visible flesh, wraps onto it and climbs head first. It stops below the wall top and below any TV, perches to sniff and look around, then climbs down head first and hops off into the water, or lets go and drops with a splash. A player who gets close can startle it off the wall. `Rats.Climb` in `Config.Vermin` holds every value.
- The `Collision` boxes sit about 1.5 studs in front of the flesh, and the flesh meshes only have box collision, so a raycast cannot find the visible surface. `wall-relief.luau` measures it instead: it loads each wall mesh used under `FleshWalls` with `AssetService:CreateEditableMeshAsync` and records the depth of both faces on a 1-stud grid with `EditableMesh:RaycastLocal`, plus the bind positions of the nine `Wall_*` bones.
- `src/client/Modules/FleshWallRelief.luau` is that recipe's output. `src/client/Modules/FleshSurface.luau` reads it by `MeshId` and moves each sample with the wall's posed and animated bones, using the same bilinear smoothstep weights the meshes were skinned with in `v9-meshes.luau`. Many walls have bones moved up to 2 studs from rest, so the raw mesh depth alone would leave rats floating or buried.

To rebuild the data after the wall meshes change, load `wall-relief.luau` as a temporary ModuleScript in the game place's edit mode, check `require(module)("plan")` (it lists each mesh with its depth range and warns about rotated bind poses), then write the string from `require(module)("source")` to `src/client/Modules/FleshWallRelief.luau`. Walls whose `MeshId` is not in the module are simply not climbed.
