# Horror school prototype

`school-v5.luau` is an edit-mode recipe. It builds a test horror school in Jxsonxn's Place (`90032095634630`, same universe as the game) and refuses to run in any other place.

The school uses the lobby's theme: a 1930s brick elementary school on a suburban street at night, under the lobby's blood moon, purple and red fog, street lights and trees. Inside, it is lit for horror: most lamps are dead, a few still burn, some glow red on emergency power, and EXIT signs and red moonlight through the windows do the rest.

The user rejected the earlier versions, and they have been removed:

- Version 1 had 8,000 parts and was cramped.
- Version 2 put AI-generated materials, then photo `Texture`s, on parts.
- Version 3 was a modern painted-block school with `MaterialVariant`s and Creator Store props. The user called it low poly and trash quality.
- Version 4 moved to the lobby theme and Roblox-made assets but had only one hall and four classrooms.

Version 5 keeps version 4's assets and look and makes the school much bigger: a lobby, a front hall, two long wings, fifteen classrooms, an office, a library, a storage room and a staff lounge around an open courtyard. Ceilings, halls and doorways are a little larger, and the lighting is darker and redder.

## Modes

Load the recipe with Lumen `load_modules` and call it with a mode:

- `plan` lists the kit folders, the rooms by kind, and whether a school and a lighting backup already exist. It changes nothing.
- `apply`:
  - Reverts any earlier lighting and lawn.
  - Recreates `MaterialService.HorrorSchoolMaterials`.
  - Replaces `Workspace.HorrorSchool`.
  - Applies the horror lighting and fills the lawn.
- `revert`:
  - Deletes `Workspace.HorrorSchool` and the materials folder.
  - Restores the place's own lighting, sky and effects.
  - Clears the lawn terrain it added and restores the grass colours.

Running `apply` twice gives the same school: the layout is seeded (`SEED`). It takes under a second and builds about 1,500 parts, 4,100 mesh parts and 150 lights.

## Kit

Every model comes from the Studio-owned `ServerStorage.HorrorSchoolKit`. The recipe reads nothing else, so the kit must stay in the place.

| Folder | Contents | Source |
|---|---|---|
| `Duvall` (72 items) | Furniture, doors, windows, wall panels, lamps, books, papers, cobwebs, dirt, puddles, leaves, hedges, ivy, weeds | Roblox's Duvall Drive packs: House Furniture Pack `10847897579` (its 101 scripts stripped), House Props Pack `10840642581`, and the landscaping from Realistic Building Pack `15029307088` |
| `Lobby` | `Tree`, `TreeTall`, `StreetLight`, `FlowerBush` | copied from the lobby place |
| `Materials` | `Brick 3`, `ConcreteZ`, `Cobblestone 3`, `Cobblestone 4` `MaterialVariant`s | copied from the lobby place |
| `Lighting` | the lobby's `Sky` (blood moon), `Atmosphere`, `ColorCorrection`, `Bloom`, `Blur`, `DepthOfField`, `SunRays` | copied from the lobby place |

`place()` clones a kit item. It then:

- strips seats, click triggers, proximity prompts, scripts, the candles and the kitchen-chair cushions;
- anchors the item, makes decoration non-colliding and turns off small shadows;
- scales it and seats it by its bounding box.

Most kit items face -Z. Wall panels, benches and the porch lamp face +X, which `FACING` corrects.

Many Creator Store school models hide a `Runtime` script and a UI, even when their description says "No scripts". Store school buildings are low poly or AI-made, and `generate_mesh` props came out cartoony. None of these are used.

## Layout

The school is built facing -X around `ORIGIN` `(400, 2.5, -200)`. The finished model is then turned 90 degrees (`YAW`), so the front faces world +Z and the blood moon (toward world -Z, about 17 degrees up) rises behind the roof. A build point `(x, y, z)` ends up at world `(400 + z, 2.5 + y, -200 - x)`. The coordinates below are in the unturned build frame.

The plan is a list of rectangles (`RECTS`). Each has an `Id`, a `Kind`, its bounds, the side and position of its door, and for classrooms the chalkboard wall, a `Style` and the board text. The recipe works out every wall from them: walls between two rectangles become one partition, walls between two halls are left open, and the outside of the building gets brick.

- **Building:** 220 by 404 studs, a U shape around an open courtyard, with an 18-stud ceiling and a brick parapet at 22.
  - **Outer walls:** plaster inside, `Brick 3` outside, with concrete plinth, cornice and coping bands.
  - **Roof:** asphalt.
  - **Floors:** wood throughout (`HS_WoodFloor`), darker in the halls.
  - **Walls:** plaster (`HS_Plaster`) above wood wainscot panels.
- **Entrance and lobby:** the lobby fills the middle of the front.
  - **Front door:** the Duvall `FrontDoor` frame with tinted wood and glass.
  - **Facade:** concrete pilasters, a porch lamp on either side (one dead), and a dark slate band reading `WESTBROOK ELEMENTARY SCHOOL`.
  - **Steps:** a landing with three steps between brick cheek walls.
  - **Inside:** benches, frames, a `WELCOME BACK STUDENTS` banner and a clock.
- **Halls:** three 24-stud halls.
  - **Front hall:** runs the whole width behind the lobby and the front rooms, with hanging EXIT signs near each end.
  - **North and south wings:** run back from each end of the front hall to the rear of the building.
  - **Overhead:** wood beams every 14 studs and pendant lamps.
  - **Walls:** cork boards of `MISSING` and warning notices, posters, benches, clocks and boxes.
  - **Floor:** scattered papers, books, dirt and puddles.
  - **Damage:** ceiling holes with hanging lath and plaster and a puddle under each.
- **Doors:** every room has the open Duvall door at 1.4 scale in a 6 by 11.6 opening, with a room plaque beside it.
- **Exits:** four exit doors at the ends of the wings and an open door from the library into the courtyard. Each has an EXIT sign over it inside, a stoop and a porch lamp outside. Only the courtyard door and one wing door have working lamps.
- **Courtyard:** open to the back lawn, with trees and benches.

| Area | Rooms |
|---|---|
| Front, either side of the lobby | 101 Office, 102, 103, 104 |
| Behind the front hall | 105, Library, 106 |
| North wing | 201, 202, 203 on the outer side; 204, 205, 206 Storage on the courtyard side |
| South wing | 207, 208, 209 on the outer side; 210, 211, 212 Lounge on the courtyard side |

**Classrooms** have:

- **Front wall:** a double chalkboard with a tray and chalk, the board text written in chalk, and a clock.
- **Teacher's area:** a teacher's desk and office chair, a filing cabinet, a coat rack, bookshelves and a cork board.
- **Seating:** four rows of two tables with wood chairs, unless the style changes them.
- **Windows:** tall windows on each outer wall.

Each classroom's `Style` sets how its furniture is arranged:

| Style | Rooms | Furniture |
|---|---|---|
| `Lesson` | 102, 201, 208 | in rows |
| `Turned` | 103, 204, 211 | every chair faces the back corner, where one chair sits alone |
| `Stacked` | 105, 205 | chairs upside down on the tables |
| `Wrecked` | 104, 203, 210 | tables and chairs tipped over, a hole in the ceiling |
| `Circle` | 106, 207 | chairs in a ring around one chair, tables pushed to the walls |
| `Pile` | 202, 209 | tables and chairs heaped into a barricade in a corner |

The boards read `QUIZ FRIDAY`, `WHO IS STILL HERE?`, `DON'T LET IT SEE YOU`, `228`, `IT KNOWS YOUR NAME`, `STAY IN YOUR SEATS`, `DON'T TURN AROUND`, `THE BELL NEVER RANG`, `COUNT THE DOORS`, `HOMEWORK: HIDE`, `WE ARE STILL HERE`, `SPELLING TEST`, `LET US OUT`, `NO RUNNING IN THE HALLS` and `WHERE DID EVERYONE GO?`.

**Other rooms:**

- **Office:** a counter, four desks, a lit desk lamp, filing cabinets, shelves and a cork board.
- **Library:** wall shelves, two rows of back-to-back shelves with one toppled in each, four reading tables, and the librarian's desk with a lit lamp.
- **Storage:** shelves, stacked crates, tipped chairs and a leaning table.
- **Lounge:** a table with six chairs and a flickering lamp on a side table.

**Windows** are `Glass`, `Broken` or `Boarded`:

- `Broken` windows lose their glass and leave shards, glass bits and leaves.
- `Boarded` windows get planks cut from the kit's wood beam mesh.
- Every window has a faint red moonlight `SurfaceLight`, brighter on the side facing the moon.

**Grounds:**

- **Paths and road:** a concrete walk from the steps to a sidewalk, curbs, and a `ConcreteZ` road along the whole front.
- **Street lights:** nineteen of the lobby's street lights along both sides of the road, three of them dead.
- **Planting:** about 45 lobby trees, hedges and ivy along the walls, and shrubs, weeds, grass and leaves.
- **Front lawn:** a brick sign reading `WESTBROOK ELEMENTARY SCHOOL / EST. 1931` and a flagpole.
- **Spawn:** `SchoolSpawn`, an invisible `SpawnLocation` on the walk, facing the front door.

## Materials

`apply` creates `MaterialService.HorrorSchoolMaterials`:

| Variant | Base | Maps from | Used for |
|---|---|---|---|
| `HS_Plaster` | Plaster | Duvall Drive plaster maps | walls and ceilings |
| `HS_WoodFloor` | WoodPlanks | Duvall Drive `Wood Floor MV` | floors |
| `HS_Brick` | copy of the lobby's `Brick 3` | lobby | outer walls, sign, cheek walls |
| `HS_Concrete` | copy of the lobby's `ConcreteZ` | lobby | trim bands, steps, walks, curbs, road |

## Lighting

`apply` starts from the lobby's look:

- **Time and position:** `ClockTime` 23.75 and `GeographicLatitude` -49.
- **Light levels:** `Brightness` 0.5, a red `ColorShift_Top`, and `ExposureCompensation` -0.4.
- **Kit effects:** the kit's `Sky`, `Atmosphere`, `ColorCorrection`, `Bloom`, `Blur`, `DepthOfField` and `SunRays`, each marked with the `HorrorSchool` attribute.

It then makes the inside darker than the lobby:

- `Ambient` is a very dark red-purple `(38, 26, 34)`, so rooms without a working lamp are nearly black.
- `OutdoorAmbient` is `(160, 110, 140)`, so the brick and the grounds still read under the moon.

The place's own effects are moved into `ServerStorage.HorrorSchool_LightingBackup` together with the original property values (JSON, `Format` 4), and `revert` puts them back.

**Lawn.** When the lawn area has no terrain, `apply` fills it with `Grass` and patches of `LeafyGrass` in the lobby's grass colours. It then clears the terrain under the road, the building, the sidewalk, the walk and the steps. The filled box and the old grass colours are stored in the backup for `revert`.

**Lights.** Every light is tagged `SchoolLight`, and its `SchoolLight` attribute holds its state: `On`, `OnShadow`, `Flicker`, `Emergency` or `Dead`. The place has no scripts, so nothing flickers yet; a runtime controller would find the lights through the tag.

| Lights | Notes |
|---|---|
| Hall pendant lamps | each one at random: about half `Dead`, the rest `On`, `Flicker` or red `Emergency`; a few chosen ones cast shadows |
| Room pendant lamps | set per room in `RECTS`, mostly `Dead` |
| EXIT signs | red glowing sign and a short red `PointLight` over every exit door and in the front hall |
| Desk lamps | in the office, the library and the lounge |
| Moon shafts | a shadowed red `SpotLight` through one window of the library, 105 and 106 |
| Porch lamps | at the front door and every exit, most of them dead |
| Street lights | along the road, a few dead |
| Facade fills | hidden `SpotLight`s, so the brick reads at night |

`LightingStyle` cannot be set from a script. Switch it to `Realistic` by hand for the intended look.

## Leftovers

These earlier assets are unused by version 5 and can be deleted by hand:

- `ServerStorage.HorrorSchoolProps`, the version 3 props.
- `MaterialService.AssistantMaterials`, the version 2 AI materials.
