import json
import os
import sys

TILING = {
    "WallUpper": ("135140186986304", "105103098383088", "110525821696210", (188, 204, 194)),
    "WallLower": ("115159668005096", "99164511644585", "122846618111245", (204, 216, 208)),
    "Floor": ("81153564489975", "104651960700208", "121157442387473", (226, 216, 206)),
    "Ceiling": ("84561312613931", "118514838508649", "113500599056401", (168, 170, 162)),
    "CeilingStained": ("74694956509848", "118514838508649", "113500599056401", (168, 170, 162)),
    "Brick": ("121954877699232", "98913893153108", "89047412553482", (226, 216, 212)),
    "Concrete": ("118412914533145", "84015467822437", "138293066756799", (232, 228, 220)),
    "Deck": ("118412914533145", "84015467822437", "138293066756799", (40, 40, 42)),
    "Walk": ("114758215045954", "103894874353535", "121978463638863", (214, 212, 208)),
    "Asphalt": ("113757385742286", "134704620255399", "110057873713180", (196, 196, 202)),
    "Trim": ("111822518478499", "81296245561227", "106092541126873", (150, 120, 100)),
    "Roof": ("125507992610368", "105036168764779", "93317580309470", (190, 190, 190)),
    "Spire": ("125507992610368", "105036168764779", "93317580309470", (150, 150, 158)),
    "Paint": ("130742718113593", "73078972303058", "94809825722267", None),
    "Iron": ("130742718113593", "73078972303058", "94809825722267", (150, 150, 140)),
    "Plaster": ("135140186986304", "105103098383088", "110525821696210", (188, 204, 194)),
    "RawPlaster": ("118412914533145", "84015467822437", "138293066756799", (235, 230, 218)),
    "TileFace": ("84561312613931", "118514838508649", "113500599056401", (168, 170, 162)),
    "Wood": ("111822518478499", "81296245561227", "106092541126873", (190, 160, 120)),
}

PLAIN = {
    "Grid": ("Metal", (176, 172, 160), 0),
    "Housing": ("Metal", (214, 212, 202), 0),
    "Louvre": ("Metal", (196, 198, 202), 0),
    "Tube": ("Neon", (214, 236, 222), 0),
    "Lens": ("Neon", (255, 40, 34), 0),
    "Chrome": ("Metal", (170, 172, 176), 0),
    "Brass": ("Metal", (150, 118, 60), 0),
    "Glass": ("Glass", (200, 220, 215), 0.45),
    "PropGlass": ("Glass", (220, 228, 228), 0.88),
    "Cable": ("Rubber", (24, 24, 24), 0),
    "Shadow": ("SmoothPlastic", (8, 8, 8), 0),
}


UNIT = {"PlasterChunk1", "PlasterChunk2", "PlasterChunk3", "TileChunk1", "TileChunk2", "Shard1", "Shard2", "Shard3", "Lath", "Stud", "CeilingTile", "BrokenTile", "TBar", "Cable"}
SPLIT = {
    "metal_trash_can": {"TrashCan": "metal_trash_can_metal_trash_can", "TrashCanRust": "metal_trash_can_metal_trash_can_rust", "TrashCanDented": "metal_trash_can_metal_trash_can_rust_001"},
    "fire_hydrant": {"fire_hydrant": "fire_hydrant_fire_hydrant_aged"},
}


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def ids_from(*paths):
    out = {}
    for path in paths:
        out.update(load(path))
    return out


def vec(values):
    return "{ " + ", ".join(f"{v:.4f}" for v in values) + " }"


def color(values):
    return "{ " + ", ".join(str(v) for v in values) + " }"


def main():
    scratch = sys.argv[1]
    out_path = sys.argv[2]
    arch_manifest = load(os.path.join(scratch, "arch", "arch_manifest.json"))
    arch_ids = ids_from(os.path.join(scratch, "arch", "ids_a.json"), os.path.join(scratch, "arch", "ids_b.json"), os.path.join(scratch, "upbatch", "ids_fix.json"))
    fix_manifest = load(os.path.join(scratch, "arch", "fix_manifest.json"))
    fix_ids = load(os.path.join(scratch, "upbatch", "ids_fix.json"))
    props = load(os.path.join(scratch, "kitgeo", "manifest.json"))
    prop_ids = ids_from(os.path.join(scratch, "kitbatch", "ids_b1.json"), os.path.join(scratch, "kitbatch", "ids_b2.json"))
    textures = load(os.path.join(scratch, "kittex", "textures.json"))
    images = load(os.path.join(scratch, "kittex", "image_ids.json"))
    lines = ["return {", "\tTiling = {"]
    for key, (c, n, r, tint) in TILING.items():
        extra = f", Tint = {color(tint)}" if tint else ""
        lines.append(f'\t\t{key} = {{ Color = "rbxassetid://{c}", Normal = "rbxassetid://{n}", Rough = "rbxassetid://{r}"{extra} }},')
    lines += ["\t},", "\tPlain = {"]
    for key, (mat, rgb, transparency) in PLAIN.items():
        lines.append(f'\t\t{key} = {{ Material = "{mat}", Color = {color(rgb)}, Transparency = {transparency} }},')
    lines += ["\t},", "\tArchitecture = {"]
    for item in arch_manifest:
        mesh = arch_ids[item["name"]]
        center = [(item["min"][i] + item["max"][i]) / 2 for i in range(3)]
        lines.append(f'\t\t{{ Name = "{item["name"]}", Mesh = "rbxassetid://{mesh}", Material = "{item["material"]}", Center = {vec(center)} }},')
    lines += ["\t},", "\tModels = {"]
    for model, results in sorted(fix_manifest.items()):
        unit = ", Unit = true" if model in UNIT else ""
        lines.append(f"\t\t{model} = {{ Kind = \"Fixture\"{unit},")
        for r in results:
            center = [(r["min"][i] + r["max"][i]) / 2 for i in range(3)]
            size = [r["max"][i] - r["min"][i] for i in range(3)]
            lines.append(f'\t\t\t{{ Mesh = "rbxassetid://{fix_ids[r["name"]]}", Material = "{r["material"]}", Center = {vec(center)}, Size = {vec(size)} }},')
        lines.append("\t\t},")
    groups = []
    for model, info in sorted(props.items()):
        if model in SPLIT:
            for alias, mesh_name in SPLIT[model].items():
                groups.append((alias, [r for r in info["meshes"] if r["name"] == mesh_name], True))
        else:
            groups.append((model, info["meshes"], False))
    for model, meshes, recenter in groups:
        entries = []
        for r in meshes:
            if r["name"] not in prop_ids:
                continue
            center = [(r["min"][i] + r["max"][i]) / 2 for i in range(3)]
            if recenter:
                center[0] = 0.0
                center[2] = 0.0
            size = [r["max"][i] - r["min"][i] for i in range(3)]
            tex = textures.get(r["name"], {})
            maps = []
            for slot in ("Color", "Normal", "Rough", "Metal"):
                path = tex.get(slot)
                if isinstance(path, str):
                    image = images.get(os.path.splitext(os.path.basename(path.replace("\\", "/")))[0])
                    if image:
                        maps.append(f'{slot} = "rbxassetid://{image}"')
            glass = "glass" in r["name"].lower()
            kind = 'Material = "PropGlass"' if glass else "Maps = { " + ", ".join(maps) + " }"
            entries.append(f'\t\t\t{{ Mesh = "rbxassetid://{prop_ids[r["name"]]}", {kind}, Center = {vec(center)}, Size = {vec(size)} }},')
        if entries:
            lines.append(f"\t\t{model} = {{ Kind = \"Prop\",")
            lines += entries
            lines.append("\t\t},")
    lines += ["\t},", "}", ""]
    with open(out_path, "w", newline="\n") as f:
        f.write("\n".join(lines))
    print("wrote", out_path, len(lines))


main()
