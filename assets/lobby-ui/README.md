# Lobby UI, version 2

Status: applied in the lobby place (`118916171408858`) on December 9, 2026. The rebuilt panels and billboards carry the `LobbyUiVersion` attribute (2). Save or publish the lobby place to keep it.

`restyle-v2.luau` is an edit-mode recipe that rebuilds the Studio-owned lobby UI. It returns a function, so load it as a temporary ModuleScript in the lobby place and call it with `"apply"`. It can be rerun: every run destroys what it built before and builds it again, inside one undo step named `Lobby UI restyle v2`.

`restyle-v1.luau` is the first pass (glass panels, chips, hairline strokes). It was rejected as too small and too busy and is kept only for reference. Do not run it.

## The look

Big, plain, white on near black. No cream, no glass, no gradients, no chips, no hairlines.

- Oswald only. Titles and buttons are Bold, row labels SemiBold, body text Medium.
- One solid panel per screen: `16, 16, 18` at 0.04 transparency, a 3 px white border, 16 px corners.
- Tiles inside a panel are solid `40, 40, 44` with no border. Tracks and secondary buttons are `70, 70, 76`.
- The primary action is a white button with dark text. Destructive actions are solid red (`226, 64, 58`).
- Nothing in a panel is smaller than 22 px at 1080p. Secondary text is white at 0.4 transparency.
- Panels are laid out in reference pixels (menu panels 1100 by 720, party panel 760 by 656) and carry a `Fit` `UIScale` that `LobbyUi` drives at runtime.

The same values live in `Config.Lobby.Ui` for the client code. Change both when the palette changes.

## What it rebuilds

- `StarterGui.ScreenGui`: restyles the four side buttons in `SideButtons_1` and `SideButtons_2` (dark fill, white border, outlined Bold title) and the `LeaveQueue` button (solid red). It keeps their names, images and layout objects.
- `StarterGui.MenuPanels`: a full-screen `Backdrop` button and the four panels `ShopFrame`, `IndexFrame`, `BadgesFrame` and `SettingsFrame`. Each has `Title`, `Status`, `ExitButton`, a `Content` scrolling frame and a hidden `Templates` frame.
  - Settings templates: `Slider` (`Label`, `Value`, `Track` with `Fill` and `Knob`, `Hit`), `Toggle` (`Label`, `Switch` with `Knob`), `Reset` (`ResetButton`).
  - Index templates: `Section`, `Grid`, `Card` (`Name`, `Meta.Rarity`, `Meta.Stat`, `Description`, `Image`).
  - Shop template: `Card` (`Thumb.Image`, `Name`, `Buy`).
  - Badges template: `Card` (`Icon.Medal`, `Icon.Image`, `Name`, `Description`, `State`).
- `StarterGui.PartyGui`: `Panel` (`Title`, `SizeLabel`, `SizeRow.Size_1..5`, `DifficultyLabel`, `DifficultyRow.Easy/Normal/Hard`, `FriendsRow.Label` and `FriendsToggle`, `MembersLabel`, `MemberList.Template`, `StartButton`, `Waiting`, `LeaveButton`) and `Toast` (a dark pill sized to its `Label`).
- `StarterGui.Teleporting_HUD.TextLabel`: Oswald Bold, white, larger text limits.
- Every `Workspace.Portal.Portal_n` `TELEPORT.billboardGui`: all old children are removed. What is left is text only, no background: a `Title` and a `Status` label in Oswald Bold with a black outline, on a 14 by 10 stud billboard 10.5 studs above the pad. Both labels are 0.85 of the billboard wide, so the one-line titles of neighbouring portals (14.5 studs apart at the closest) never touch. An empty portal shows `CREATE PARTY` on one line over `0 / 5`.

The client and server find all of this by name, so keep the names when editing the recipe. `MenuButtonsController` treats any button whose name contains `shop`, `index`, `badges` or `settings` as an opener and any containing `exit` or `close` as a closer, so nothing else inside a panel may use those words.

## What drives it

- `src/client/Modules/LobbyUi.luau`: fonts, tweens, button feedback, switches, and the `Fit` scale.
- `src/client/Controllers/MenuButtonsController.luau`: opens and closes the panels, the backdrop, the side button feedback.
- `src/client/Controllers/MenuPanelsController.luau`: fills the four panels from `Config.Settings`, `Config.Index`, `Config.Shop` and `Config.Badges`.
- `src/client/Controllers/PartyController.luau`: the party panel, the toast, and hiding the player's own portal billboard.
- `src/server/Systems/PartySystem.luau`: writes the billboard text and places both labels from `Config.Lobby.Party.Billboard` (`IdleLayout` for an empty portal, `PartyLayout` once a party exists, `LabelWidth` for both).

## Running it

1. Open the lobby place in Studio, in edit mode.
2. Take a checkpoint of `game.StarterGui` and `game.Workspace.Portal`, or be ready to undo.
3. Load `assets/lobby-ui/restyle-v2.luau` as a temporary ModuleScript (with lumen: `load_modules`, label `lobbyui`).
4. Run `require(module)("apply")`. It returns one line per area it rebuilt.
5. Remove the temporary ModuleScript.

Calling the function with anything other than `"apply"` changes nothing and returns a reminder.

## Notes

- The game place has its own copy of `Teleporting_HUD`, which this recipe has not been run against. To match, set its `TextLabel` to Oswald Bold, white, with a `UITextSizeConstraint` of 24 to 56.
- Shop and Badges are templates. Their cards come from `Config.Shop.Items` and `Config.Badges.List`, and both lists hold placeholders.
- `TextScaled` stops at 100 px, so billboard text stops growing once a player stands close to a portal.
