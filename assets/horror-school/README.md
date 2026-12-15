# Horror school prototype

`school-v8` is an edit-mode recipe (a folder module: `init.luau`, `Remesh.luau` and the generated `Kit.luau`). It builds a test horror school in Jxsonxn's Place (`90032095634630`, same universe as the game) and refuses to run in any other place.

The school is a 1930s brick elementary school on a suburban street at night, under the lobby's blood moon. Inside, it follows a reference photo the user supplied of an abandoned classroom: stained dark green plaster walls with a wood chair rail, a worn plank floor, a stained drop ceiling of acoustic tiles, and recessed fluorescent ceiling panels that throw cold white-green pools of light and leave everything else close to black.

The user rejected the earlier versions, and they have been removed:

- Version 1 had 8,000 parts and was cramped.
- Version 2 put AI-generated materials, then photo `Texture`s, on parts.
- Version 3 was a modern painted-block school with `MaterialVariant`s and Creator Store props. The user called it low poly and trash quality.
- Version 4 moved to the lobby theme and Roblox-made assets but had only one hall and four classrooms.
- Version 5 was the full U-shaped school with an 18-stud ceiling. It is kept in git history (commit `80b0987`).
- Version 6 made it taller and bigger for a large entity and added the damage. Its surfaces used the Duvall Drive plaster and floor maps and the lobby's brick, under the lobby's pink fog and grade, with warm pendant lamps. The user called the textures "trash" and "semi realistic" and asked for PBR textures and new lighting. It was never committed.
- Version 7 put photo-scanned PBR `MaterialVariant`s on every surface and replaced the lamps with fluorescent ceiling panels and the `Realistic` light. The user rejected it because the building was still made of parts: "ur using parts instead of models and meshes". Its builder lives on unchanged inside version 8.

Version 8 keeps version 7's plan, sizes, damage, props and lighting, and replaces the parts with meshes:

- **Architecture:** every wall, floor, ceiling, trim run, brick facade, step, sidewalk, road, tower surface and the spire is a baked `MeshPart`. They are 65 meshes made in Blender from the version 7 layout, with bevelled reveals, moulded trim profiles, real ceiling tiles on a T-bar grid, and a bellcast spire. Each carries a `SurfaceAppearance` with the same PBR maps.
- **Fixtures:** the fluorescent panels, emergency lamps, EXIT sign housings, lockers and radiators are modelled meshes.
- **Debris:** plaster chunks, broken edges, fallen and hanging tiles, grid bars, wires, glass, lath and studs are modelled meshes, scaled to the parts they replace.
- **Props:** CC0 Poly Haven photoscans replace the classroom tables and chairs, the teacher desks and office chairs, the crates, the picture frames and the part clocks. More are added: lockers, radiators, trash cans, extinguishers, fire alarms, security cameras, a wheelchair, wet floor signs, storage shelving and boxes, lounge armchairs and a TV, books, binders and clipboards, hydrants and utility boxes.
- **Duvall wood:** the remaining Duvall wood (doors, windows, shelves, tables) is tinted darker, since it read orange.

## The entity

No entity model exists yet, so the school is sized for an envelope 24 studs tall and 12 studs wide:

- **Room doors:** the open Duvall door at 3 times scale, in a 12.9 by 24.9 stud opening.
- **Ceiling:** 34 studs, with the light panels flush in it. A panel hanging from one end comes no lower than about 29 studs.
- **Breaches:** 15 by 23 studs.

These values are stored as attributes on `Workspace.HorrorSchool`: `EntityHeight`, `EntityWidth`, `DoorWidth`, `DoorHeight` and `CeilingHeight`. A future entity or pathfinding setup can read them there.

## Modes

Load the recipe with Lumen `load_modules` and call it with a mode:

- `plan` lists the kit folders, the mesh kit, the rooms by kind, whether a school and a lighting backup already exist, and the current `LightingStyle`. It changes nothing.
- `apply`:
  - Reverts any earlier lighting and lawn.
  - Creates or updates the variants in `MaterialService.HorrorSchoolMaterials` and removes any others in that folder.
  - Replaces `Workspace.HorrorSchool`: builds the version 7 layout, then runs `Remesh.run`, which swaps it to meshes (see below).
  - Applies the lighting and fills the lawn.
- `layout` does the same as `apply` without the mesh pass, leaving the version 7 part layout. It exists only to dump the plan when the architecture has to be baked again.
- `revert`:
  - Deletes `Workspace.HorrorSchool` and the materials folder.
  - Restores the place's own lighting, sky, effects and `LightingStyle`.
  - Clears the lawn terrain it added and restores the grass colours.

Running `apply` twice gives the same school, because the layout and the mesh pass are both seeded (`SEED` in each file). It loads 151 mesh assets (in batches of 12 through `AssetService:CreateMeshPartAsync`) and places about 2,870 mesh parts and 230 lights.

`apply` updates existing variants in place and never recreates them. Each new `MaterialVariant` with maps costs a rate-limited texture pack upload, and a playtest shows the plain base material until that upload has gone through.

## Kit

Every model comes from the Studio-owned `ServerStorage.HorrorSchoolKit`, so the kit must stay in the place.

| Folder | Contents | Source |
|---|---|---|
| `Duvall` (72 items) | Furniture, doors, windows, lamps, books, papers, cobwebs, dirt, puddles, leaves, hedges, ivy, weeds | Roblox's Duvall Drive packs: House Furniture Pack `10847897579` (its 101 scripts stripped), House Props Pack `10840642581`, and the landscaping from Realistic Building Pack `15029307088` |
| `Lobby` | `Tree`, `TreeTall`, `StreetLight`, `FlowerBush` | copied from the lobby place |
| `Lighting` | the lobby's `Sky` (blood moon), `Atmosphere`, `ColorCorrection`, `Bloom`, `Blur`, `DepthOfField`, `SunRays` | copied from the lobby place |
| `Materials` | the lobby's `MaterialVariant`s | unused since version 7 |

`place()` clones a kit item. It then:

- strips seats, click triggers, proximity prompts, scripts, the candles and the kitchen-chair cushions;
- anchors the item, makes decoration non-colliding and turns off small shadows;
- scales it and seats it by its bounding box.

Most kit items face -Z. Benches and the porch lamp face +X, which `FACING` corrects.

Many Creator Store school models hide a `Runtime` script and a UI, even when their description says "No scripts". Store school buildings are low poly or AI-made, and `generate_mesh` props came out cartoony. None of these are used.

The scale-ups use the same kit items at a larger `Scale`:

| Item | Scale |
|---|---|
| Room doors | 3 |
| Front door | 1.75 |
| Windows | 1.8 |
| Chalkboards | 2.4 |
| Cobwebs | 1.8 |

After the mesh pass, the only visible parts left are thin markings and text: notices, claw marks, scrapes, chalk, the height chart, the banner, plaques, the red writing, the tower clock faces, cords, and the black gaps behind fallen panels.

## Mesh pass

`Remesh.run(root, ctx)` runs after the version 7 builder has turned and parented the school. `ctx` passes in the layout helpers it needs (`ROT`, `RECTS`, `SIDES`, `sideLine`, `linePoint`, `wallFree`, `windows`). The pass:

1. **Loads** every mesh id in `Kit.luau` once, as template `MeshPart`s.
2. **Architecture:** places the 65 baked meshes at their stored centres in `HorrorSchool.Architecture`. Then it retires the parts they replace: the shell, finish trim, door thresholds and steps, entrance, grounds paving and tower surfaces listed in `REPLACED`, and every `BoardFrame` and `ChalkTray`. A retired part that collides, or carries a `SurfaceGui`, light, decal, emitter or attachment, stays as an invisible proxy with the `MeshProxy` attribute. The proxies keep the collision and the text. Every other retired part is destroyed. The meshes themselves have collision and queries off.
3. **Fixtures:** each `Troffer` gets the panel mesh at its `Housing` pose. Its tubes are `Neon` when lit, dimmer for `Flicker` and `Swung`, and grey `Glass` when dead. The `Diffuser` stays invisible to hold the `SurfaceLight` and the `SchoolLight` tag. Emergency boxes get the lamp mesh. EXIT signs get the housing mesh, and their part shrinks to an invisible face that keeps the glowing text.
4. **Debris:** the parts named in `swapRules()` become unit meshes (`PlasterChunk1..3`, `TileChunk1..2`, `CeilingTile`, `BrokenTile`, `TBar`, `Cable`, `Shard1..3`, `Lath`, `Stud`), turned and scaled to the part's box. Plaster takes the wall material of the part it replaces.
5. **Clocks:** wall clocks become the Poly Haven `wall_clock`. The tower clocks stay.
6. **Furniture:**
   - In classrooms, each `Table` becomes three `SchoolDesk_01` (scaled to the 3.03-stud table height, so the papers and books still sit on top) and each `WoodChair` a `SchoolChair_01`.
   - Everywhere, each `StudyDesk` becomes a `metal_office_desk`, each `OfficeChair` a `GreenChair_01`, each `WoodBox` a cardboard box or wooden crate, and each Duvall `Frame` a hanging picture frame.
   - Each replacement keeps the original's facing and is lowered or raised to the original's lowest point, so tipped, stacked and piled pieces stay where they were.
7. **Furnishing:**
   - **Halls:** banks of 2 to 4 lockers where the wall is free, one sometimes open. Trash cans, extinguishers, fire alarms and trash bags along the walls, a security camera high on each end wall, a wheelchair in the south hall and a wet floor sign in the front hall.
   - **Rooms:** radiators under most room windows. Steel shelving, boxes, crates, a broom, bleach and a wet floor sign in storage. Two armchairs and a TV on a stand in the lounge. Encyclopedia sets on the library tables, and binders and clipboards on desks.
   - **Grounds:** hydrants and utility boxes on the sidewalks.
   - A new piece is skipped when a spatial query finds anything already in its space. The new props have `CanQuery` on, so they block each other.
8. **Tint:** every Duvall `Wood` or `WoodPlanks` mesh with a white `SurfaceAppearance` is tinted `(142, 134, 128)`.

Poly Haven models face -Z (the camera side in Blender's front view). That matches the recipe's facing, so no model needs a turn (`PROP_FACING` is empty). The school desk's open book box is on its +Z side, where the student sits. The metal desk's drawers are on its -Z side, toward the teacher.

## Mesh kit

`assets/horror-school/kit` holds the pipeline that made the meshes. Its outputs are already uploaded, and the ids are in `school-v8/Kit.luau`, so it only needs to run again to change a mesh.

| Step | Tool | Output |
|---|---|---|
| Dump the layout | run the recipe in `layout` mode, then `kit/dump_plan.luau` (rows of `top\|parent\|name\|class\|shape\|material\|variant\|color\|transparency\|position\|rotation\|size\|path\|attributes\|collides` in `Plan###` ModuleScripts), export them with Lumen `export_scripts`, then `kit/parse_plan.py <exported folder> plan.json` | `plan.json`, 3,492 part rows |
| Bake the architecture | `blender -b --factory-startup -P kit/blender/architecture.py -- plan.json <out> manifest.json` | 65 modules (one per 250-stud cell and material), about 144,000 triangles |
| Model the fixtures and debris | `kit/blender/fixtures.py -- <out> manifest.json` | the panel, emergency lamp, EXIT housing, lockers, radiator and 14 unit debris meshes |
| Fetch and import props | `python kit/fetch_polyhaven.py <dl> <names>`, then `kit/blender/polyhaven.py -- <out> <dl> manifest.json Name[:triangles[:rename]]...` | props grounded at y 0, centred, decimated where needed |
| Prop textures | `python kit/textures.py <manifest> <out> <names> <site-packages>` | 1024 px colour, normal, roughness and metalness PNGs per mesh |
| Upload | `kit/upload.luau` in `upload` mode, after loading the geometry modules with Lumen `load_modules`; images with Lumen `upload_assets` | mesh and image asset ids |
| Generate the kit | `python kit/make_kit.py <scratch folder> school-v8/Kit.luau` | `Kit.luau` |

Mesh notes:

- **Coordinates:** the Blender scripts write Roblox `(x, y, z)` as Blender `(-x, z, y)`, a proper rotation, so the face winding survives. `export_geometry.py` maps it back and flips V.
- **Centring:** `EditableMesh` vertices are not recentred when a `MeshPart` is made, so the exporter centres every mesh on its bounding box and keeps the world bounds. The recipe places each mesh at the centre of those bounds.
- **Size limits:** one `EditableMesh` takes at most 60,000 vertices and 20,000 triangles, and one ModuleScript holds under 200,000 characters of source. The geometry is therefore stored as base64 chunks under a folder module.
- **Upload limits:** Lumen `load_modules` takes at most 8 MB and 20 paths per call. Upload names are cut at 50 characters.
- **UVs:** the architecture UVs are planar and world-anchored at each material's `PERIOD`, so the pattern runs straight across meshes. The ceiling keeps the 5-stud tile lattice from each room's corner.

The props are CC0 Poly Haven models: `SchoolDesk_01`, `SchoolChair_01`, `metal_office_desk`, `GreenChair_01`, `ArmChair_01`, `WoodenTable_02`, `television_02`, `wall_clock`, `hanging_picture_frame_01` and `_02`, `metal_trash_can`, `trashbag`, `korean_fire_extinguisher_01`, `fire_alarm`, `security_camera_01`, `wheelchair_01`, `WetFloorSign_01`, `steel_frame_shelves_01`, `cardboard_box_01`, `plastic_crate_01`, `wooden_crate_01`, `plastic_broom`, `bleach_bottle`, `book_encyclopedia_set_01`, `binder_notebook`, `clipboard`, `fire_hydrant` and `utility_box_01`. A few more are uploaded but not placed yet: `wooden_bookshelf_worn`, `drawer_cabinet`, `desk_lamp_arm_01`, `projector_screen`, `standing_chalkboard_01`, `painted_wooden_chair_02` and `mounted_fluorescent_lights`.

## Materials

The baked meshes' `SurfaceAppearance`s use the same maps as these variants (the `Tiling` table in `Kit.luau`, with tints from the version 7 colours, and a darker brown for the trim). The variants themselves now only dress the few parts left.

`apply` keeps eleven variants in `MaterialService.HorrorSchoolMaterials`. Each has a 1024 px colour, normal and roughness map, uploaded to the place owner's account. The scans are CC0, from Poly Haven and ambientCG. The `MATERIALS` table holds the asset ids.

| Variant | Base | Scan | Studs per tile | Used for |
|---|---|---|---|---|
| `HS_WallUpper` | Plaster | Poly Haven `blue_plaster_weathered`, hue-shifted to green | 12 | walls above the chair rail |
| `HS_WallLower` | Plaster | Poly Haven `peeling_painted_wall`, recoloured dark green | 10 | walls below the chair rail |
| `HS_Floor` | WoodPlanks | Poly Haven `old_wood_floor` | 14 | floors, darker in the halls |
| `HS_Ceiling` | Plaster | ambientCG `OfficeCeiling001` | 30 | ceiling tiles |
| `HS_CeilingStained` | Plaster | the same scan with water stains painted on | 30 | some ceiling panels |
| `HS_Brick` | Brick | Poly Haven `red_brick_03` | 6 | outer walls, tower, sign, cheek walls |
| `HS_Concrete` | Concrete | Poly Haven `concrete_wall_006` | 10 | plinth, sill and head courses, cornice, coping, steps, curbs, tower bands |
| `HS_Walk` | Pavement | Poly Haven `dirty_concrete` | 14 | walk and sidewalks |
| `HS_Asphalt` | Asphalt | Poly Haven `asphalt_02` | 16 | road |
| `HS_Trim` | Wood | Poly Haven `wood_table_worn`, brightened | 6 | baseboards, chair rails, picture rails, thresholds, chalkboard frames |
| `HS_Roof` | Asphalt | Poly Haven `tarred_gravel` | 12 | roof |

Keep every uploaded image a plain surface. Roblox moderates images that look like blood or gore, so the ceiling stains are brown water marks and the walls carry only dirt and peeling paint.

### How the pattern sits on a part

This section describes the version 7 parts, which the baked meshes follow. A `MaterialVariant` pattern is anchored to each part, not to the world. Two parts that meet do not line up unless their sizes and positions are multiples of the pattern. On the bottom face of a part, the pattern starts at the part's local +X, -Z corner. `Part.Color` multiplies the colour map. The recipe is built around this:

- **Ceiling:** the ceiling scan is six tiles across, so one pattern is 30 studs of 5-stud tiles (`TILE`, `CEIL_PERIOD`). Each room's ceiling is cut into 30-stud panels starting from the room's `(x1, z0)` corner. A whole panel is turned by a random quarter turn and is stained by `STAIN_CHANCE`. A partial panel, or one with a hole in it, uses the clean variant unturned, so its grid still lines up. The stains fade out before the border of the stained map, so no stain is cut at a panel edge.
- **Lights and holes:** `snapLine` and `snapCell` put every light panel, ceiling hole and missing tile on the 5-stud tile lattice.
- **Brick:** each straight run of outer wall is built in three bands: below the sills, the piers between the openings, and above the heads. Continuous concrete `SillCourse` and `HeadCourse` bands cover the joints between them, so no brick part is cut in the middle of the pattern where it shows.
- **Floors:** each floor part is turned so the planks run along the room's long axis.

## Layout

The school is built facing -X around `ORIGIN` `(400, 2.5, -200)`. The finished model is then turned 90 degrees (`YAW`), so the front faces world +Z. A build point `(x, y, z)` ends up at world `(400 + z, 2.5 + y, -200 - x)`. The coordinates below are in the unturned build frame.

The blood moon sits toward world -Z, about 17 degrees up, almost straight behind the tower. The spawn is across the street, far enough back that the parapet does not hide the moon, so the first view is the clock tower against the moon.

The plan is a list of rectangles (`RECTS`). Each has:

- an `Id`, a `Kind` and its bounds;
- the side and position of its door;
- for classrooms, the chalkboard wall, a `Style` and the board text;
- optionally a `Scrawl` for the back wall, a `Chart` flag for the height chart, ceiling `Holes`, and a `Lights` list.

The recipe works out every wall from the rectangles. A wall between two rectangles becomes one partition, a wall between two halls is left open with a wood threshold on the floor, and the outside of the building gets brick. `BREACHES` adds the smashed openings, and `EXITS` adds the outside doors.

- **Building:** 330 by 614 studs, a U shape around an open courtyard, with a 34-stud ceiling and a brick parapet at 40.
  - **Outer walls:** `HS_Brick` with concrete plinth, sill course, head course, cornice and coping.
  - **Roof:** tarred gravel.
  - **Floors:** worn wood planks throughout, darker in the halls.
  - **Walls:** two-tone green plaster, split at the 8-stud chair rail (`DADO`): peeling dark green below, weathered green above. A wood baseboard, the chair rail and a picture rail at 20 studs run round every room and break for doors and windows.
  - **Ceilings:** acoustic tile panels with recessed light panels, some stained, some with missing tiles.
- **Clock tower:** a 24-stud square brick tower on the lobby roof, rising to 76 studs.
  - **Faces:** concrete bands, two dark lancet windows on each face, and a glowing 12-stud clock on the front and both sides.
  - **Spire:** a slate bellcast spire (one baked mesh over four invisible `CornerWedgePart`s) with a metal finial.
- **Entrance and lobby:** the lobby fills the middle of the front.
  - **Front door:** the Duvall `FrontDoor` frame with tinted wood and glass.
  - **Facade:** concrete pilasters, a porch lamp on either side (one dead), and a dark slate band reading `WESTBROOK ELEMENTARY SCHOOL`.
  - **Steps:** a landing with steps between brick cheek walls.
  - **Inside:** benches, frames, a `WELCOME BACK STUDENTS` banner, a clock, `IT GREW` in red marker, claw marks, drag marks, and the height chart.
- **Halls:** three 40-stud halls.
  - **Front hall:** runs the whole width behind the lobby and the front rooms, with EXIT signs hanging near each end.
  - **North and south wings:** run back from each end of the front hall to the rear of the building.
  - **Overhead:** one light panel every 20 studs down the middle, and a missing ceiling tile about every 40 studs.
  - **Walls:** cork boards of `MISSING` and warning notices, posters, benches (some tipped), clocks and boxes.
  - **Damage:** claw marks high on the walls, two lines of red writing per hall, drag marks on the floor, and ceiling holes with a puddle under each.
  - **Floor:** scattered papers, books and dirt.
- **Doors:** every room has the open Duvall door in its 12.9 by 24.9 opening, with a room plaque beside it.
- **Breaches:** four places where the entity broke through a wall: 103 into the front hall, 202 and 204 into the north hall, and 211 into the south hall. Each has:
  - jagged plaster edges with broken lath and studs;
  - plaster chunks, lath and a fallen rail on both sides;
  - a dust emitter;
  - claw marks beside the opening and drag marks out into the hall.
- **Ceiling holes:** a hole in the tile grid shows the black void above, with the bare metal grid bars across it, one bar and one tile hanging down, loose wires, and broken tiles and dirt on the floor below.
- **Exits:** four exit doors at the ends of the wings and an open door from the library into the courtyard. Each has an EXIT sign over it inside, a stoop and a porch lamp outside. Only the courtyard door and one wing door have working lamps.
- **Courtyard:** open to the back lawn, with trees and benches.

| Area | Rooms |
|---|---|
| Front, either side of the lobby | 101 Office, 102, 103, 104 |
| Behind the front hall | 105, Library, 106 |
| North wing | 201, 202, 203 on the outer side; 204, 205, 206 Storage on the courtyard side |
| South wing | 207, 208, 209 on the outer side; 210, 211, 212 Lounge on the courtyard side |

**Classrooms** have:

- **Front wall:** a large chalkboard with a wood frame, a tray and chalk, the board text written in chalk, and a clock.
- **Teacher's area:** a teacher's desk and office chair, a filing cabinet, a coat rack, bookshelves and a cork board.
- **Seating:** three to five rows of two or three tables with wood chairs, depending on the room size, unless the style changes them.
- **Windows:** tall windows on each outer wall.
- **Back wall:** red marker writing in the rooms that have a `Scrawl`.
- **Height chart:** room 105 also has a children's height chart. The pencil marks for AMY, JOSH, MIA and SAM sit around 4 studs, and red marks read `IT - MARCH`, `IT - APRIL` and `IT - MAY` at 9, 16 and 24 studs.

Each classroom's `Style` sets how its furniture is arranged:

| Style | Rooms | Furniture |
|---|---|---|
| `Lesson` | 102, 201, 208 | in rows |
| `Turned` | 103, 204, 211 | every chair faces the back corner, where one chair sits alone |
| `Stacked` | 105, 205 | chairs upside down on the tables |
| `Wrecked` | 104, 203, 210 | tables and chairs tipped over, a hole in the ceiling, a fallen light panel, claw marks and drag marks, and red writing (`IT FITS NOW`, `IT GREW`, `DON'T LOOK UP`) |
| `Circle` | 106, 207 | chairs in a ring around one chair, tables pushed to the walls |
| `Pile` | 202, 209 | tables and chairs heaped into a barricade in a corner |

The boards read:

- `QUIZ FRIDAY`
- `WHO IS STILL HERE?`
- `DON'T LET IT SEE YOU`
- `228`
- `IT KNOWS YOUR NAME`
- `STAY IN YOUR SEATS`
- `DON'T TURN AROUND`
- `THE BELL NEVER RANG`
- `IT GREW AGAIN`
- `HOMEWORK: HIDE`
- `WE ARE STILL HERE`
- `SPELLING TEST`
- `LET US OUT`
- `NO RUNNING IN THE HALLS`
- `WHERE DID EVERYONE GO?`

**Red writing.** The halls take their lines in turn from `WRITING`:

- `IT GREW`
- `IT FITS NOW`
- `THEY MADE THE DOORS BIGGER`
- `DON'T LOOK UP`
- `IT CAN HEAR YOU`
- `STAY UNDER THE DESKS`
- `IT IS STILL HERE`
- `THE CEILINGS WERE NEVER THIS HIGH`

**Notices.** Some notices also mention the entity: `IT CAN'T FIT THROUGH THE DOORS`, `THEY MADE THE DOORS BIGGER` and `IT WAS TALLER THAN THE CEILING`.

**Other rooms:**

- **Office:** a counter of two tables, six desks (one chair tipped), a lit desk lamp, a row of filing cabinets (one pulled out), shelves and a cork board.
- **Library:** shelves along both long walls, two rows of back-to-back stacks with one toppled in each, six reading tables, and the librarian's desk with a lit lamp.
- **Storage:** shelves, stacked crates, tipped chairs and a leaning table.
- **Lounge:** a table with six chairs and a flickering lamp on a side table.

**Windows** are `Glass`, `Broken` or `Boarded`:

- `Broken` windows lose their glass and leave shards, glass bits and leaves.
- `Boarded` windows get planks cut from the kit's wood beam mesh.
- Every window has a faint red moonlight `SurfaceLight`, brighter on the side facing the moon.

**Grounds:**

- **Paths and road:** a 16-stud concrete walk from the steps to the sidewalk, sidewalks on both sides of the street, curbs, and an asphalt road 760 studs long.
- **Street lights:** 26 of the lobby's street lights along both sidewalks, five of them dead.
- **Planting:** about 50 lobby trees, hedges and ivy along the walls, and shrubs, weeds, grass and leaves.
- **Front lawn:** a brick sign reading `WESTBROOK ELEMENTARY SCHOOL / EST. 1931` and a 40-stud flagpole.
- **Spawn:** `SchoolSpawn`, an invisible `SpawnLocation` on the far sidewalk, facing the front door.

## Lighting

`apply` sets `LightingStyle` to `Realistic` and keeps the lobby's night sky:

- **Time and position:** `ClockTime` 23.75 and `GeographicLatitude` -49, which put the blood moon behind the tower.
- **Sky:** the kit's blood moon `Sky`.

Everything else is set for the reference photo, in `LIGHTING_PROPS` and `EFFECTS`:

- **Inside:** `Ambient` is a near-black green `(20, 26, 24)`, so a room without a working light panel is close to black.
- **Outside:** `OutdoorAmbient` is `(205, 176, 196)` with `Brightness` 1.6 and `ExposureCompensation` 0.2, so the brick and the grounds read under the moon. The inside is not lit by it.
- **Atmosphere:** thin and dark (`Density` 0.2, `Haze` 1), with no pink.
- **Grade:** a slightly desaturated, cool green `ColorCorrection` (`Saturation` -0.22, `Contrast` 0.16, tint `(236, 246, 240)`).
- **Bloom:** only on the lit panels (`Threshold` 1.4).
- **Off:** `Blur`, `DepthOfField` and `SunRays` are disabled.

The effects are clones of the kit's, each marked with the `HorrorSchool` attribute and then overridden from `EFFECTS`.

The place's own effects are moved into `ServerStorage.HorrorSchool_LightingBackup` together with the original property values (JSON, `Format` 5) and the original `LightingStyle` (the `Style` attribute), and `revert` puts them back.

**Lawn.** When the lawn area has no terrain, `apply` fills it with `Grass` and patches of `LeafyGrass` in the lobby's grass colours. It then clears the terrain under the road, the building, both sidewalks, the walk and the steps. The filled box and the old grass colours are stored in the backup for `revert`.

**Light panels.** `troffer()` lays out each ceiling light as a 10 by 5 stud recessed fluorescent panel. It places a `Diffuser` holding a cold white-green `SurfaceLight` pointing down (`LIGHTS.Tube`), and a small `PointLight` 4 studs below it (`LIGHTS.TubeGlow`) that lights the ceiling around the panel. The mesh pass then puts the panel mesh in place: a flanged pan, a parabolic louvre and three tubes. A panel that would overlap a ceiling hole is left out.

Every light is tagged `SchoolLight`. Its `SchoolLight` attribute holds its state:

| State | Meaning |
|---|---|
| `On` | lit |
| `OnShadow` | lit and casting shadows |
| `Flicker` | lit at reduced brightness |
| `Emergency` | a dead panel with a red emergency lamp beside it; the panel is tagged `Dead` and the red lens `Emergency` |
| `Swung` | lit at reduced brightness, hanging from one end on a cord, with a black gap in the ceiling |
| `Fallen` | unlit, face down on the floor with snapped cords and broken glass, with a black gap in the ceiling |
| `Dead` | unlit |

The place has no scripts, so nothing flickers or swings yet. A runtime controller would find the lights through the tag.

| Lights | Notes |
|---|---|
| Hall panels | random states: 40% `Dead`, 22% `Flicker`, 20% `On`, 8% `Swung`, 5% `Fallen`, 5% `Emergency`; a few chosen ones cast shadows |
| Room panels | each `Lights` entry in `RECTS` is a pair of panels across the room, mostly `Dead`; an `Emergency`, `Fallen` or `Swung` entry applies to one panel of the pair and the other is `Dead` |
| Tower clocks | glowing clock faces |
| EXIT signs | red glowing sign and a short red `PointLight` over every exit door and in the front hall |
| Desk lamps | in the office, the library and the lounge |
| Moon shafts | a shadowed red `SpotLight` through one window of the library, 105 and 106 |
| Porch lamps | at the front door and every exit, most of them dead |
| Street lights | along both sidewalks, a few dead |
| Facade fills | hidden `SpotLight`s, so the brick reads at night |

## Leftovers

These earlier assets are unused by version 8 and can be deleted by hand:

- `ServerStorage.HorrorSchoolProps`, the version 3 props.
- `MaterialService.AssistantMaterials`, the version 2 AI materials.
- `ServerStorage.HorrorSchoolKit.Materials`, the lobby `MaterialVariant` copies.

A paid alternative was found but not used: the "Realistic High School" model pack (`80945030410131`, $4.99).
