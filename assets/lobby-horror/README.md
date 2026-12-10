# Lobby horror

`lobby-horror.luau` is an edit-mode recipe for the lobby place (`118916171408858`). It turns the lobby sky into a blood moon over a red sky and places the monsters that hover over the three front houses behind the portals. The map, the lighting, and the monster models are Studio-owned. Save or publish the lobby place after running it.

## Running it

Load the module into the lobby Studio (for example with Lumen `load_modules`) and call it in edit mode:

```lua
local recipe = require(path.to["lobby-horror"])
print(recipe("plan"))
print(recipe("apply"))
print(recipe("revert"))
```

Every mode returns a JSON report of the current lighting values and of each model and spot in `Workspace.LobbyMonsters`.

- `plan` changes nothing.
- `apply` sets the lighting and sky, creates `Workspace.LobbyMonsters` and its spot parts if missing, and prepares and places each monster listed in `MONSTERS` that is in the folder. A listed monster that is not in the folder is reported as `missing`. Running `apply` again is safe.
- `revert` restores the lighting values saved by the first `apply` and clears the saved copy. It does not touch the monsters. To remove them, delete `Workspace.LobbyMonsters`.

## Lighting

The moon is the sun. With `ClockTime` 12 and `GeographicLatitude` -49, the sun sits 18 degrees up toward -Z, over the centre house as seen from the spawn. `SunTextureId` is a blood moon image at `SunAngularSize` 24, the stars and the real moon are off, and a red `Atmosphere`, `SunRays`, and `ColorCorrection` tint the scene. The `Sky` uses the Apocalypse skybox faces turned by `SkyboxOrientation` (0, 180, 0), so the planet baked into that skybox sits behind the spawn instead of over the houses. A night sky was tried first and rendered black.

The first `apply` stores every lighting value it changes as JSON in the `LobbyHorrorPrevious` attribute on `Lighting`, but only when no saved copy exists, so later runs never overwrite the original night lighting. `revert` reads it back.

## Monsters

The monsters are copies of the game place models, not new assets:

| Model | Spot | Scale | Notes |
| --- | --- | --- | --- |
| `FatherFester` | (1.6, 60, -168), centre house | 1.7 times its base scale (0.05), so 0.085 | Faces away from the spawn, pitched back 40 degrees so it looms over the house. Its `AnimSaves` clips are trimmed. |
| `BoiledOne` | (-56, 50, -150), left house | 1.6 | Faces the spawn. Its skin layers are animated by `MonsterSkin`. |
| `Locust` | (54, 46, -139), right house | 1 times its base scale | Not added yet. |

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
- **Lurches and glitches:** it lurches at the camera now and then, and glitch bursts jump it sideways or make it vanish for a few frames.
- **Animation:** it plays its `KeyframeSequence` clips through `src/client/Modules/BoneClip.luau` (sampled at runtime, no upload needed). Clips are chosen at random by weight, with crossfades and stutters.
- **Joint motion:** every bone or `Motor6D` gets a writhe, twitches, and spasms on top of the clip.
- **Glow:** a red flickering `PointLight` shines toward the spawn.

## Adding the Locust

1. Copy the Locust model into `Workspace.LobbyMonsters` and name it `Locust`. Any other name works if the model has a `LobbyMonster` attribute set to `Locust`.
2. Run `recipe("apply")`. It anchors the model, converts any bone welds, faces it toward the spawn, and centres it on `LocustSpot` over the right house. Change `MONSTERS.Locust.scale` in the recipe and run `apply` again if it is too big or too small.
3. Optionally, add a `Locust` entry to `Config.Lobby.Monsters.Types`:
   - **Without an entry:** the model plays every `KeyframeSequence` it contains and uses the default writhe and twitch settings.
   - **With an entry:** set `Clips`, `Joints`, `Writhe`, and `Twitch` patterns the way `FatherFester` and `BoiledOne` do.
4. Save or publish the lobby place.
