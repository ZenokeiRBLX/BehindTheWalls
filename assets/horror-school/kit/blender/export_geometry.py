import base64
import json
import os
import struct

import bpy
import bmesh
from mathutils import Vector

STUDS_PER_METRE = 1 / 0.28


def to_roblox(v):
    return (-v[0], v[2], v[1])


def b64(data):
    return base64.b64encode(data).decode("ascii")


def evaluated_mesh(obj):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    evaluated = obj.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(evaluated, preserve_all_data_layers=True, depsgraph=depsgraph)
    mesh.transform(obj.matrix_world)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    if hasattr(mesh, "calc_normals_split"):
        mesh.calc_normals_split()
    return mesh


def collect(objects, scale):
    groups = {}
    for obj in objects:
        if obj.type != "MESH":
            continue
        mesh = evaluated_mesh(obj)
        uv_layer = mesh.uv_layers.active.data if mesh.uv_layers.active else None
        names = [slot.material.name if slot.material else "Default" for slot in obj.material_slots] or ["Default"]
        for poly in mesh.polygons:
            key = names[poly.material_index] if poly.material_index < len(names) else names[0]
            group = groups.setdefault(key, {"positions": {}, "uvs": {}, "normals": {}, "pos": [], "uv": [], "nor": [], "tris": []})
            corner = []
            for loop_index in poly.loop_indices:
                loop = mesh.loops[loop_index]
                co = mesh.vertices[loop.vertex_index].co
                p = tuple(round(c * scale, 5) for c in to_roblox(co))
                n = to_roblox(loop.normal)
                n = tuple(int(round(max(-1.0, min(1.0, c)) * 32767)) for c in n)
                if uv_layer:
                    u, v = uv_layer[loop_index].uv
                else:
                    u, v = 0.0, 0.0
                t = (round(u, 6), round(1.0 - v, 6))
                ids = []
                for store, arr, value in ((group["positions"], group["pos"], p), (group["uvs"], group["uv"], t), (group["normals"], group["nor"], n)):
                    index = store.get(value)
                    if index is None:
                        index = len(arr)
                        store[value] = index
                        arr.append(value)
                    ids.append(index)
                corner.append(ids)
            group["tris"].append(corner)
        bpy.data.meshes.remove(mesh)
    return groups


def write_group(path, name, material, group, extra=None):
    pos, uv, nor, tris = group["pos"], group["uv"], group["nor"], group["tris"]
    if len(pos) > 60000 or len(tris) > 20000:
        raise RuntimeError(f"{name} over the EditableMesh limit: {len(pos)} vertices, {len(tris)} triangles")
    lo = [min(p[i] for p in pos) for i in range(3)]
    hi = [max(p[i] for p in pos) for i in range(3)]
    mid = [(lo[i] + hi[i]) / 2 for i in range(3)]
    pb = b"".join(struct.pack("<3f", p[0] - mid[0], p[1] - mid[1], p[2] - mid[2]) for p in pos)
    ub = b"".join(struct.pack("<2f", *t) for t in uv)
    nb = b"".join(struct.pack("<3h", *n) for n in nor)
    tb = bytearray()
    for corner in tris:
        tb += struct.pack("<3H", corner[0][0], corner[1][0], corner[2][0])
        tb += struct.pack("<3H", corner[0][1], corner[1][1], corner[2][1])
        tb += struct.pack("<3H", corner[0][2], corner[1][2], corner[2][2])
    blob = pb + ub + nb + bytes(tb)
    offsets = {"Positions": 0, "Uvs": len(pb), "Normals": len(pb) + len(ub), "Triangles": len(pb) + len(ub) + len(nb), "Bytes": len(blob)}
    text = b64(blob)
    chunk = 189996
    pieces = [text[i:i + chunk] for i in range(0, len(text), chunk)]
    folder = os.path.splitext(path)[0]
    os.makedirs(folder, exist_ok=True)
    for old in os.listdir(folder):
        os.remove(os.path.join(folder, old))
    lines = [
        "return {",
        f'\tName = "{name}",',
        f'\tMaterial = "{material}",',
        f"\tVertexCount = {len(pos)},",
        f"\tUvCount = {len(uv)},",
        f"\tNormalCount = {len(nor)},",
        f"\tTriangleCount = {len(tris)},",
        f"\tChunks = {len(pieces)},",
        f"\tOffsets = {{ Positions = {offsets['Positions']}, Uvs = {offsets['Uvs']}, Normals = {offsets['Normals']}, Triangles = {offsets['Triangles']}, Bytes = {offsets['Bytes']} }},",
        f"\tMin = {{ {lo[0]:.4f}, {lo[1]:.4f}, {lo[2]:.4f} }},",
        f"\tMax = {{ {hi[0]:.4f}, {hi[1]:.4f}, {hi[2]:.4f} }},",
    ]
    for key, value in (extra or {}).items():
        lines.append(f"\t{key} = {json.dumps(value)},")
    lines += ["}", ""]
    with open(os.path.join(folder, "init.luau"), "w", newline="\n") as f:
        f.write("\n".join(lines))
    for index, piece in enumerate(pieces, 1):
        with open(os.path.join(folder, f"Chunk{index}.luau"), "w", newline="\n") as f:
            f.write(f'return "{piece}"\n')
    return {"name": name, "material": material, "vertices": len(pos), "triangles": len(tris), "min": lo, "max": hi}


def safe(text):
    return "".join(c if c.isalnum() else "_" for c in text)


def export_objects(out_dir, base_name, objects, scale=1.0, material_names=None, extra=None):
    os.makedirs(out_dir, exist_ok=True)
    groups = collect(objects, scale)
    results = []
    for material, group in sorted(groups.items()):
        label = (material_names or {}).get(material, safe(material))
        name = base_name if len(groups) == 1 else f"{base_name}_{label}"
        results.append(write_group(os.path.join(out_dir, name + ".luau"), name, material, group, extra))
    return results


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.objects):
        for item in list(block):
            block.remove(item)


def ground_and_center(objects):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for obj in objects:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            w = obj.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    offset = Vector((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z))
    for obj in bpy.context.scene.objects:
        if obj.parent is None:
            obj.location += offset
    bpy.context.view_layer.update()


def decimate(objects, limit):
    total = 0
    for obj in objects:
        if obj.type == "MESH":
            total += sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if total <= limit:
        return total
    ratio = limit / total
    for obj in objects:
        if obj.type == "MESH":
            mod = obj.modifiers.new("Decimate", "DECIMATE")
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
    return total


def import_polyhaven(dl_dir, name, out_dir, limit=18000, rename=None):
    clear_scene()
    folder = os.path.join(dl_dir, name)
    gltf = [f for f in os.listdir(folder) if f.endswith(".gltf")][0]
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, gltf))
    objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    ground_and_center(objects)
    before = decimate(objects, limit)
    materials = {}
    for obj in objects:
        for slot in obj.material_slots:
            mat = slot.material
            if not mat or mat.name in materials:
                continue
            images = {}
            if mat.use_nodes:
                for node in mat.node_tree.nodes:
                    if node.type == "TEX_IMAGE" and node.image:
                        images[node.image.name] = bpy.path.abspath(node.image.filepath)
            materials[mat.name] = images
    results = export_objects(out_dir, rename or name, objects, STUDS_PER_METRE, extra={"Source": name})
    return {"name": rename or name, "source": name, "triangles_before": before, "meshes": results, "materials": materials}
