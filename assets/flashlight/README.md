# Flashlight assets, version 3

Status: applied in the game place (`115970043416367`) on December 9, 2026. `ReplicatedStorage.Assets.Items.Flashlight` has `BuildVersion` 3. Save or publish the game place to keep it.

`build-flashlight-v3.luau` is an edit-mode recipe. It returns a function, so load it as a temporary ModuleScript in the game place and call it. It can be rerun: it always rebuilds from the backup it made on the first run.

## What it builds

A big black aluminium flashlight with a knurled grip, a chrome bezel and a glass lens. It is the mesh and texture the game used before version 2, rebuilt clean and larger in first person, without the outline and glow parts the old asset carried.

- Mesh `rbxassetid://186494905` with texture `rbxassetid://186494927`, built with `AssetService:CreateMeshPartAsync` as a `SmoothPlastic` `MeshPart` of 0.52 by 0.52 by 2.2 studs (`BASE_SIZE` times `HANDLE_SCALE` or `BODY_SCALE`). The lens faces the part's front (-Z).
- `ON` click sound: the one from the old asset when the backup has it, otherwise `rbxassetid://9120091950`.

Layout under `ReplicatedStorage.Assets.Items.Flashlight`:

- `Server.Flashlight`: a `Model` whose `PrimaryPart` is the `Handle` mesh. `Handle` holds the `Lens` attachment at the front of the barrel and the `Motor6d` the server moves into the hand. Its C0 and C1 are copied from the old asset, so `Flashlight_Equip` still drives it through the `Handle` part name.
- `Client.Flashlight`: the same mesh as a `Model` with a `Body` part. The local player sees this copy in their own hand, in place of the hidden server handle.
- Both models have a `LensGlow` part: a thin neon disc welded just inside the lens, fully transparent, tagged with the `FlashlightLens` attribute. The scripts fade it in while the light is on.
- `ON`: the click `Sound`, at the folder root.

Neither model has a light, beam, particle emitter or highlight. `FlashlightSystem` builds the lights other players see and `FlashlightController` builds the local beam, both from `Config.Flashlight`, and both delete any `Light`, `Highlight` or `SelectionBox` an asset brings with it.

## What it replaces

Version 2 was a yellow PBR utility flashlight (Creator Store asset 12672488451) shown as a camera-locked viewmodel. Version 3 goes back to the black flashlight and to holding it in the animated hand.

The version 1 assets (the old handle with its `Highlight` outline, the `FlashNode` light part, the `OnFx.OnUi` glow and the `BOARD` billboard) were moved to `ServerStorage.Flashlight_V1Backup` on the first run and are left there. To go back, delete the `Server` and `Client` folders and move the backup's copies into place; the scripts still accept any `Model` or `BasePart` named `Flashlight`.

## Tuning

- Size: `HANDLE_SCALE` (what other players see) and `BODY_SCALE` (the local copy) in the recipe, or `Config.Flashlight.Local.ItemScale` for the local copy without a rebuild.
- Grip in the hand, as other players see it: `Config.Flashlight.Grip`.
- Where the local copy sits: it is pivoted at the hidden server handle and pushed `Config.Flashlight.Local.ItemOffset` along its aim, so a more negative Z moves it further forward into view. `ArmOffset` moves both arms.
- Glow disc: `GLOW_DIAMETER`, `GLOW_THICKNESS` and `LENS_INSET` in the recipe.
