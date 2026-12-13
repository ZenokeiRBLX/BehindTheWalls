# Lobby horror

`lobby-horror.luau` is an edit-mode recipe for the lobby place (`118916171408858`). It gives the original night lobby a blood moon and a slightly redder tint, places the monsters that lurk behind the three front houses behind the portals, prepares the monsters that appear in the moon, and adds faint steam rising outside the barrier around the street. The map, the lighting, and the monster models are Studio-owned. Save or publish the lobby place after running it.

## Running it

Load the module into the lobby Studio (for example with Lumen `load_modules`) and call it in edit mode:

```lua
local recipe = require(path.to["lobby-horror"])
print(recipe("plan"))
print(recipe("apply"))
print(recipe("moon"))
print(recipe("steam"))
print(recipe("revert"))
```

Every mode returns a JSON report of the current lighting values and of each model and spot in `Workspace.LobbyMonsters`.

- `plan` changes nothing.
- `apply` sets the lighting and sky, creates `Workspace.LobbyMonsters` and its spot parts if missing, prepares and places each monster listed in `MONSTERS` that is in the folder, then runs `moon` and `steam`. A listed monster that is not in the folder is reported as `missing`. Running `apply` again is safe.
- `moon` prepares only the moon rigs listed in `MOON_MONSTERS` (see [Moon monsters](#moon-monsters)).
- `steam` builds or updates only `Workspace.Map.Steam` (see [Steam](#steam)).
- `revert` restores the lighting values saved by `apply`, clears the saved copy, and deletes `Workspace.Map.Steam`. It does not touch the monsters. To remove them, delete `Workspace.LobbyMonsters`.

## Lighting

The lobby keeps its original night: the same skybox, stars, haze density, exposure, and contrast. The recipe only changes these:

| Property | Original | Now | Why |
| --- | --- | --- | --- |
| `ClockTime`, `GeographicLatitude` | 23.85, -45.8 | 23.75, -49 | Lowers the moon to about 17 degrees up, straight over the centre house from the spawn. |
| `Sky.MoonTextureId`, `MoonAngularSize` | Crescent, 10 | Blood moon (`rbxassetid://5386005817`), 22 | A large, full blood moon. |
| `Ambient`, `ColorShift_Top` | Blue-violet | Muted red-violet, crimson | Moonlit surfaces pick up red. |
| `Atmosphere.Color`, `Decay` | Pale blue, violet | Mauve-crimson | The night haze turns from blue to purple-red. |
| `ColorCorrection.Saturation`, `TintColor` | -0.625, white | -0.3, faint pink | Lets the red read without changing the overall darkness. |

`apply` saves the value of every property it changes as JSON in the `LobbyHorrorPrevious` attribute on `Lighting`. It records a property only the first time it changes it, so later runs never overwrite the original night lighting. `revert` reads it back.

## Monsters

The monsters are copies of the game place models, not new assets. Each sits behind its house, so the roof and the tree line hide its lower body:

| Model | Spot | Scale | Notes |
| --- | --- | --- | --- |
| `FatherFester` | (2, 40, -212), behind the centre house | 1.7 times its base scale (0.05), so 0.085 | Faces away from the spawn, pitched back 40 degrees so it rears up over the house. Its `AnimSaves` clips are trimmed. |
| `BoiledOne` | (-58, 33, -203), behind the left house | 1.6 | Faces the spawn. It keeps the in-game `BoiledSkin` and skin decals, animated by `MonsterSkin`. |
| `Locust` | (52, 30, -188), behind the right house | 1 times its base scale | Not added yet. |

For each monster, `apply`:

- Keeps the model's own scale in the `LobbyBaseScale` attribute and scales relative to it, so a model with a small base scale such as Father Fester's 0.05 is not blown up.
- Turns any `RigidConstraint` that holds a part to a bone (Father Fester's eyes) into a `FollowBone` attribute naming the bone, then removes the constraint. The client moves those parts with the bone every frame.
- Resets every `Bone.Transform` and anchors every part with collision, touch, and query off.
- Trims Father Fester's clips once (tracked by the `LobbyTrimmed` attribute): `Move_Start` and `Move_End` are deleted, the kept clips keep every third or second keyframe (`CLIP_STEPS`), and the finger poses matching `_[012]_[lr]$` are dropped. The client adds its own motion to those joints. This took the model from 34,016 pose objects to 6,831.
- Faces the model toward or away from the spawn at (-2, 0, 40) and centres its bounding box on its spot.

The spots are invisible 4-stud parts named `<Model>Spot` in the same folder.

## In game

`src/client/Controllers/LobbyMonstersController.luau` animates every `Model` in `Workspace.LobbyMonsters` on the client, tuned by `Config.Lobby.Monsters`. Settings come from the `Types` entry named by the model's `LobbyMonster` attribute, or by the model's name, merged over the global defaults.

- **Hover:** the model bobs, drifts, sways, and turns a little toward the camera.
- **Peek:** every so often it ducks down behind its house, stays hidden for a moment, and slowly rises again (`Peek`). The Boiled One comes back up in its `Grip` pose.
- **Lurches and glitches:** it lurches at the camera now and then, and glitch bursts jump it sideways or make it vanish for a few frames.
- **Clips:** it plays its `KeyframeSequence` clips through `src/client/Modules/BoneClip.luau` (sampled at runtime, no upload needed). Clips are chosen at random by weight, with crossfades and stutters. Father Fester uses his idle, alert, and moving clips.
- **Poses:** a type with a `Poses` list blends between poses picked at random by weight. Each pose is built from `Aim` (points an arm chain, from its root bone to the bone named in `Tips`, along a direction) and `Turn` (rotates every bone matching a pattern), both in the mesh's rest frame. The Boiled One has `Hang`, `Reach`, `Grip`, `Loom`, `Scream`, and `Tilt`.
- **Look:** a type with a `Look` entry turns its `Chain` of neck and head bones from its `Forward` face direction toward the camera, so it stares down at the player. The turn is clamped to `MaxDegrees` and eased by `Smoothing`. Father Fester and the Boiled One both use it.
- **Joint motion:** every bone or `Motor6D` gets a writhe, twitches, and spasms on top of all of the above.
- **Glow:** a red flickering `PointLight` shines toward the spawn.

`src/client/Controllers/LobbyMoonController.luau` adds a soft red glow around the moon, tuned by `Config.Lobby.Moon`. It is a `LobbyMoonGlow` ScreenGui of stacked, low-opacity circles placed over the moon every frame. Their combined opacity peaks at `Opacity` over the moon and tapers to nothing at `OuterDegrees`. It pulses slowly and fades out while a ray toward the moon hits something solid; parts at least 95% transparent, such as invisible barriers, are skipped. A glow in the 3D world would not work: the night haze fogs anything far enough away to sit behind the houses.

## Moon monsters

Now and then a faint black monster appears in the blood moon, flickers in and out, and leaves. Two models in `Workspace.LobbyMonsters` drive it. They are copies of the game place monsters, used only as invisible animation rigs:

| Model | Source | Scale | Act |
| --- | --- | --- | --- |
| `MoonWatcher` | `Boiled_One` | 2.25 | `Rise`: rises from behind the rocks in front of the moon, holds poses, and sinks again. |
| `MoonCrawler` | `Father Fester` | 0.9 times its base scale (0.05), so 0.045 | `Cross`: crawls flat across the moon as if seen from above, either straight across or circling the disc. Keeps only the `SM_FatherFester|3_Moving` clip. |

For each model in `MOON_MONSTERS`, `moon`:

- Removes everything that is not the skinned mesh and its bones: appearance, decals, lights, particles, sounds, scripts, constraints, values, humanoids, every part with no bone in it, and every clip not listed in `clips`.
- Makes every part black, `SmoothPlastic`, and fully transparent, so the rig never shows in the world or the editor.
- Scales it relative to `LobbyBaseScale`, makes the largest part its `PrimaryPart`, and parks it 215 studs from the spawn toward the moon.

On the client, `LobbyMonstersController` runs a moon director tuned by `Config.Lobby.Monsters.Moon`:

- After `FirstDelay`, and then `Gap` seconds after each act, it picks one type that has a `Moon` entry, by `Weight`, and never the same one twice in a row when there is a choice.
- It places the rig relative to a fixed eye at the spawn (`Moon.Eye`) along `Lighting:GetMoonDirection()`, so the act is the same wherever the player stands.
- A `Rise` act rises from `Sink` studs below its `Offset` over `RiseSeconds`, stays `Stay` seconds while blending its poses, and sinks over `SinkSeconds`.
- A `Cross` act lasts `Seconds` and runs along a weaving chord (`Span` studs either side of a random point within `Wander` of the centre). With `OrbitChance` it instead circles the disc at `OrbitRadius` for `OrbitTurns` over `OrbitSeconds`, spiralling in and out over the first and last `OrbitBlend` of the act.
- During an act the monster flickers (`Moon.Flicker`): visible for `On` seconds at a random `Strength`, gone for `Off` seconds, sometimes only a `Blink`. Each act fades in and out over `FadeSeconds`, and each type's `Moon.Opacity` caps how dark it gets.
- `LobbyMonstersController.getMoonVeil(model)` returns how hidden a moon monster is, from 0 (fully shown) to 1 (hidden).

`LobbyMoonController` draws it, tuned by `Config.Lobby.Moon.Silhouette`:

- A local `LobbyMoonSilhouette` part sits `Distance` studs from the camera toward the moon, sized to the moon's `DiscDegrees`.
- A `SurfaceGui` of the same name in `PlayerGui`, adorned to that part, holds a black `ViewportFrame` with a `UICorner` that clips it to a circle like the moon. The `SurfaceGui` must live in `PlayerGui`: a `ViewportFrame` in a `SurfaceGui` parented to the part draws nothing.
- Every frame it copies the rigs' part positions and bone transforms into copies inside the viewport, whose camera sits at `Moon.Eye` looking at the moon, and sets the viewport's transparency from the veil and `Opacity`.
- Because the disc is a surface in the world, the houses, trees, and rocks in front of the moon hide the monster where they cross it.
- The red moon glow is a `ScreenGui`, so it draws over the silhouette and would turn the black figure dark red. While a figure shows, the glow's peak eases down by `GlowDim` (smoothed over `GlowDimSeconds`) so the figure reads as a black shadow; set `GlowDim` to 0 to keep the glow steady.

To change a moon monster's size, edit its `scale` in `MOON_MONSTERS`, run `recipe("moon")`, and save the place. To make it look bigger without the recipe, lower its `Moon.Distance` in the config and scale its stud values (`Offset`, `Sink`, `Span`, `Wander`, `Weave`, `OrbitRadius`, `Glitch.Offset`) by the same ratio, so it keeps its place on the disc.

## Steam

`steam` builds `Workspace.Map.Steam`, a folder of invisible anchor parts, each with a `Steam` `ParticleEmitter`. The emitters use the built-in `smoke_main` texture in a pale mauve that the red moonlight tints (`LightInfluence` 0.55). Every anchor is outside the invisible walls in `Workspace.Terrain.BARRIERS` (about x -40 to 37 and z -84 to 86), so no steam rises inside the play area, and the steam is kept faint.

| Kind | Where | Look |
| --- | --- | --- |
| `Plume` | Five spots in the yards between the houses and at the tree line | Slow, faint columns that widen to about 26 studs as they rise and drift with the wind. |
| `Vent` | Six spots just outside the barrier: two on each side and one beyond each front corner | Short, faint wisps that puff up from the ground. |

`STEAM_KINDS` holds each kind's size, lifetime, speed, rate, transparency, spread, wind, and drag. `STEAM_SPOTS` lists every anchor's name, kind, and position. Running `steam` again updates every listed anchor and deletes anything else in the folder. The map's two original `SmokeBeam` columns are left as they are.

## Adding the Locust

1. Copy the Locust model into `Workspace.LobbyMonsters` and name it `Locust`. Any other name works if the model has a `LobbyMonster` attribute set to `Locust`.
2. Run `recipe("apply")`. It anchors the model, converts any bone welds, faces it toward the spawn, and centres it on `LocustSpot` behind the right house. Change `MONSTERS.Locust.scale` in the recipe and run `apply` again if it is too big or too small.
3. Optionally, add a `Locust` entry to `Config.Lobby.Monsters.Types`:
   - **Without an entry:** the model plays every `KeyframeSequence` it contains, peeks, and uses the default writhe and twitch settings.
   - **With an entry:** set `Clips`, `Joints`, `Writhe`, `Twitch`, `Poses`, and `Look` the way `FatherFester` and `BoiledOne` do.
4. Save or publish the lobby place.
