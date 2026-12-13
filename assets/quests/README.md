# Flesh World quest assets

Status: applied in the game place (`115970043416367`) on December 12, 2026 (`QuestBuild` 1). Map Creation does not have it.

`build-quests.luau` is an edit-mode recipe. It returns a function: load it as a temporary ModuleScript and call it with `"plan"`, `"preview"`, `"apply"` or `"revert"`. `plan` changes nothing and lists what `apply` would do. `preview` builds a closed exit hole, an open exit hole and the hammer under `Workspace.LumenPreview.QuestPreview`, far from the map, so they can be looked at in edit mode. `apply` and `revert` are each one undo step. Everything the recipe makes carries the `QuestBuild` attribute, and `apply` and `revert` only replace or remove instances that have it.

The quest code is `QuestSystem`, `HammerSystem`, `QuestController`, `HammerController` and `PromptController`, tuned by `Config.Quests`, `Config.Hammer` and `Config.Prompts`.

## What it builds

- `ReplicatedStorage.Assets.Items.StaticHammer`, the static hammer that every client clones for the hand, the pickup and the hotbar icon. The `Body` is a claw hammer `MeshPart` (mesh `4709100212`, made with `AssetService:CreateMeshPartAsync`) scaled to 2 studs long, untextured dark metal. Six `Static` `Texture`s (the CRT static atlas `79102717337929`) cover it, and two slightly larger `ForceField` shells, `GhostRed` and `GhostBlue`, make the red and blue fringes. `HammerController` moves the shells sideways and changes their transparency every frame, and scrolls the static. The `Grip` attachment is where the hand holds it. The `Head` attachment, on the striking face, carries the `Crackle` spark emitter and is where the client puts its faint `StaticGlow` light.
- `ServerStorage.Maps.SignalMaze.ExitHole`, the exit, 120 studs north of the stove (map `Origin` plus `(0, 0, -120)`). It is tagged `ExitHole`, has the `Open` attribute (false), and is `Atomic` so it streams in whole. Its parts are:
  - `Center`, the `PrimaryPart`, just above the water.
  - `Collision`, an invisible cylinder 9.2 studs across that players stand on while the hole is closed. `QuestSystem` turns its collision off when the hole opens.
  - `Void`, a black disc that turns opaque as the hole opens.
  - `Rim`, two rings of flesh balls.
  - `Petals`, 10 flesh flaps that close the hole. `QuestController` folds them down into the hole when it opens.
  - `Glow`, a red `PointLight` that is off until the hole opens.
  - `Mist`, a smoke emitter that is off until the hole opens.
- Eight `SoundService` templates:

| Name | Asset | Volume | Rolloff |
|---|---|---|---|
| `Hammer_Swing` | `9120972321` | 0.5 | 60 |
| `Hammer_Hit` | `9113524447` | 0.6 | 70 |
| `Tv_Crack` | `9114592102` | 0.6 | 90 |
| `Tv_Shatter` | `9114592716` | 0.75 | 120 |
| `Tv_Spark` | `9116275998` | 0.45 | 60 |
| `Stove_Off` | `9118727872` | 0.6 | 50 |
| `ExitHole_Open` | `9114220912` | 0.8 | 400 |
| `Quest_TvSignal` | `9125774615` | 0.35 | 70 (looped) |

The sound picks were made without listening to them. Audition them in Studio and swap any that sound wrong by changing the `SoundId` on the template.
