# Flashlight assets, version 2

Status: applied in the game place (`115970043416367`) on December 9, 2026. `ReplicatedStorage.Assets.Items.Flashlight` has `BuildVersion` 2. Save or publish the game place to keep it.

`build-flashlight-v2.luau` is an edit-mode recipe. It returns a function, so load it as a temporary ModuleScript in the game place and call it. It can be rerun: it always rebuilds from the backup it made on the first run.

## What it builds

The mesh is the Creator Store asset 12672488451, "PBR Flashlight (Tool)" by mrdfrost: a worn yellow utility flashlight with colour, normal, metalness and roughness maps. Only the mesh and its textures are used. The Tool, its scripts and its lights are not.

- Mesh `rbxassetid://11330926980`, built with `AssetService:CreateMeshPartAsync` and resized to 0.274 by 0.274 by 1.412 studs (`BASE_SIZE` times `SCALE`). The lens faces the part's front (-Z).
- `SurfaceAppearance` maps: colour `11330932710`, normal `11330932665`, metalness `11330932531`, roughness `11330932636`.
- `ON` click sound: the one from the old asset when the backup has it, otherwise `rbxassetid://9120091950`.

Layout under `ReplicatedStorage.Assets.Items.Flashlight`:

- `Server.Flashlight`: a `Model` whose `PrimaryPart` is the `Handle` mesh. `Handle` holds the `Lens` attachment at the front of the barrel and the `Motor6d` the server moves into the hand. Its C0 and C1 are copied from the old asset, so `Flashlight_Equip` still drives it through the `Handle` part name.
- `Client.Flashlight`: the same mesh as a `Model` with a `Body` part, used as the first-person viewmodel.
- Both models have a `LensGlow` part: a thin neon disc welded just inside the lens, fully transparent, tagged with the `FlashlightLens` attribute. The scripts fade it in while the light is on.
- `ON`: the click `Sound`, at the folder root.

Neither model has a light, beam, particle emitter or highlight. `FlashlightSystem` builds the lights other players see and `FlashlightController` builds the local beam, both from `Config.Flashlight`, and both delete any `Light`, `Highlight` or `SelectionBox` an asset brings with it.

## What it replaces

The version 1 assets (the old handle with its `Highlight` outline, the `FlashNode` light part, the `OnFx.OnUi` glow and the `BOARD` billboard) are moved to `ServerStorage.Flashlight_V1Backup` on the first run and left there. To go back, delete the `Server` and `Client` folders and move the backup's copies into place; the scripts still accept any `Model` or `BasePart` named `Flashlight`.

## Tuning

- Size: `SCALE` in the recipe, or `Config.Flashlight.Local.ItemScale` for the viewmodel only.
- Grip in the hand, as other players see it: `Config.Flashlight.Grip`.
- Position on screen: `Config.Flashlight.Local.View.Grip`.
- Glow disc: `GLOW_DIAMETER`, `GLOW_THICKNESS` and `LENS_INSET` in the recipe.
